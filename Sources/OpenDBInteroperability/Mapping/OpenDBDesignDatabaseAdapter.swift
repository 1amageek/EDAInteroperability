import CircuiteFoundation
import DesignDatabaseCore
import Foundation

public struct OpenDBDesignDatabaseAdapter: Sendable {
  public init() {}

  public func export(
    snapshot: DesignReferenceReadSnapshot,
    mapping: OpenDBSchemaMapping,
    requiresSemanticCompleteness: Bool = true
  ) throws(OpenDBInteroperabilityError) -> OpenDBExport {
    var selected: [(DesignEntityRecord, OpenDBObjectMapping)] = []
    do {
      for objectMapping in mapping.objects {
        let query = try DesignQuery(
          source: .facet(objectMapping.facetID, kind: objectMapping.kindID),
          executionPolicy: DesignQueryExecutionPolicy()
        )
        let result = try snapshot.execute(query)
        selected += result.records.map { ($0, objectMapping) }
      }
    } catch let error {
      throw .database(error)
    }

    let availableEntityIDs = Set(selected.map { $0.0.key.entityID })
    var losses: [InteroperabilityLoss] = []
    var objects: [OpenDBObjectRecord] = []
    for (record, objectMapping) in selected {
      let mappedFields = Dictionary(uniqueKeysWithValues: objectMapping.fields.map {
        ($0.fieldID, $0.propertyName)
      })
      let mappedRelations = Dictionary(uniqueKeysWithValues: objectMapping.relations.map {
        ($0.relationID, $0.relationName)
      })
      var properties: [String: OpenDBValue] = [:]
      var relations: [String: Set<String>] = [:]
      for (fieldID, value) in record.fields {
        guard let propertyName = mappedFields[fieldID] else {
          losses.append(try loss(
            code: "opendb-unmapped-field",
            message: "Canonical field \(fieldID.rawValue) has no OpenDB property mapping.",
            path: "entity/\(record.key.entityID)/field/\(fieldID.rawValue)"
          ))
          continue
        }
        properties[propertyName] = OpenDBValue(value)
      }
      for (relationID, targetIDs) in record.relations {
        guard let relationName = mappedRelations[relationID] else {
          losses.append(try loss(
            code: "opendb-unmapped-relation",
            message: "Canonical relation \(relationID.rawValue) has no OpenDB relation mapping.",
            path: "entity/\(record.key.entityID)/relation/\(relationID.rawValue)"
          ))
          continue
        }
        var mappedTargets = Set<String>()
        for targetID in targetIDs {
          guard availableEntityIDs.contains(targetID) else {
            losses.append(try loss(
              code: "opendb-unmapped-relation-target",
              message: "Relation target \(targetID) is outside the exported object mapping.",
              path: "entity/\(record.key.entityID)/relation/\(relationID.rawValue)"
            ))
            continue
          }
          mappedTargets.insert(targetID.description)
        }
        relations[relationName] = mappedTargets
      }
      for index in record.spatialEntries.indices {
        losses.append(try loss(
          code: "opendb-unmapped-spatial-entry",
          message: "Generic OpenDB object exchange does not map canonical spatial entries.",
          path: "entity/\(record.key.entityID)/spatial/\(index)"
        ))
      }
      do {
        objects.append(try OpenDBObjectRecord(
          oid: record.key.entityID.description,
          objectKind: objectMapping.objectKind,
          properties: properties,
          relations: relations
        ))
      } catch let error {
        throw error
      }
    }

    let report = InteroperabilityReport(
      sourceSystem: .lsi,
      targetSystem: .openDB,
      direction: .exportFromLSI,
      sourceDigest: snapshot.stateDigest,
      mappedObjectCount: UInt64(objects.count),
      unmappedSemanticCount: UInt64(losses.filter { $0.severity == .error }.count),
      losses: losses
    )
    if requiresSemanticCompleteness, !report.isSemanticallyComplete {
      throw .semanticLoss(report)
    }
    do {
      return OpenDBExport(
        document: try OpenDBDocument(
          sourceRevision: snapshot.revision,
          sourceScopeDigest: snapshot.stateDigest,
          objects: objects
        ),
        report: report
      )
    } catch let error {
      throw error
    }
  }

  public func prepareImport(
    _ document: OpenDBDocument,
    into destination: DesignReferenceReadSnapshot,
    mapping: OpenDBSchemaMapping,
    requiresSemanticCompleteness: Bool = true
  ) throws(OpenDBInteroperabilityError) -> OpenDBImportPlan {
    let mappingByKind = Dictionary(uniqueKeysWithValues: mapping.objects.map {
      ($0.objectKind, $0)
    })
    var losses: [InteroperabilityLoss] = []
    var hasUnrepresentableSemantics = false
    var acceptedObjects: [(OpenDBObjectRecord, OpenDBObjectMapping)] = []
    let kindByOID = Dictionary(uniqueKeysWithValues: document.objects.map { ($0.oid, $0.objectKind) })
    var entitySchemasByObjectKind: [String: DesignEntitySchema] = [:]

    for objectMapping in mapping.objects {
      let facetSchema: DesignFacetSchema
      do {
        facetSchema = try destination.facetSchema(objectMapping.facetID)
      } catch {
        hasUnrepresentableSemantics = true
        losses.append(try loss(
          code: "opendb-unknown-canonical-facet",
          message: "Canonical facet \(objectMapping.facetID.rawValue) is unavailable at the destination revision.",
          path: "mapping/\(objectMapping.objectKind)/facet"
        ))
        continue
      }
      guard let entitySchema = facetSchema.entities.first(where: {
        $0.kindID == objectMapping.kindID
      }) else {
        hasUnrepresentableSemantics = true
        losses.append(try loss(
          code: "opendb-unknown-canonical-kind",
          message: "Canonical kind \(objectMapping.kindID.rawValue) is unavailable at the destination revision.",
          path: "mapping/\(objectMapping.objectKind)/kind"
        ))
        continue
      }
      let schemaFieldIDs = Set(entitySchema.fields.map(\.id))
      let schemaRelationIDs = Set(entitySchema.relations.map(\.id))
      for field in objectMapping.fields where !schemaFieldIDs.contains(field.fieldID) {
        hasUnrepresentableSemantics = true
        losses.append(try loss(
          code: "opendb-unknown-canonical-field",
          message: "Canonical field \(field.fieldID.rawValue) is unavailable at the destination revision.",
          path: "mapping/\(objectMapping.objectKind)/property/\(field.propertyName)"
        ))
      }
      for relation in objectMapping.relations where !schemaRelationIDs.contains(relation.relationID) {
        hasUnrepresentableSemantics = true
        losses.append(try loss(
          code: "opendb-unknown-canonical-relation",
          message: "Canonical relation \(relation.relationID.rawValue) is unavailable at the destination revision.",
          path: "mapping/\(objectMapping.objectKind)/relation/\(relation.relationName)"
        ))
      }
      entitySchemasByObjectKind[objectMapping.objectKind] = entitySchema
    }

    for object in document.objects {
      guard let objectMapping = mappingByKind[object.objectKind],
        let entitySchema = entitySchemasByObjectKind[object.objectKind]
      else {
        losses.append(try loss(
          code: "opendb-unmapped-object-kind",
          message: "OpenDB object kind \(object.objectKind) has no canonical mapping.",
          path: "object/\(object.oid)"
        ))
        continue
      }
      let propertyNames = Set(objectMapping.fields.map(\.propertyName))
      let relationNames = Set(objectMapping.relations.map(\.relationName))
      for propertyName in object.properties.keys where !propertyNames.contains(propertyName) {
        losses.append(try loss(
          code: "opendb-unmapped-property",
          message: "OpenDB property \(propertyName) has no canonical field mapping.",
          path: "object/\(object.oid)/property/\(propertyName)"
        ))
      }
      let fieldsByProperty = Dictionary(uniqueKeysWithValues: objectMapping.fields.map {
        ($0.propertyName, $0.fieldID)
      })
      let fieldSchemasByID = Dictionary(uniqueKeysWithValues: entitySchema.fields.map {
        ($0.id, $0)
      })
      for (propertyName, value) in object.properties {
        guard let fieldID = fieldsByProperty[propertyName],
          let fieldSchema = fieldSchemasByID[fieldID]
        else { continue }
        guard value.hasValidPayload, value.designValueKind == fieldSchema.valueKind else {
          hasUnrepresentableSemantics = true
          losses.append(try loss(
            code: "opendb-incompatible-property-value",
            message: "OpenDB property \(propertyName) cannot satisfy canonical field \(fieldID.rawValue).",
            path: "object/\(object.oid)/property/\(propertyName)"
          ))
          continue
        }
      }
      let propertyByField = Dictionary(uniqueKeysWithValues: objectMapping.fields.map {
        ($0.fieldID, $0.propertyName)
      })
      for fieldSchema in entitySchema.fields where fieldSchema.isRequired {
        guard let propertyName = propertyByField[fieldSchema.id],
          object.properties[propertyName] != nil
        else {
          hasUnrepresentableSemantics = true
          losses.append(try loss(
            code: "opendb-missing-required-property",
            message: "OpenDB object cannot satisfy required canonical field \(fieldSchema.id.rawValue).",
            path: "object/\(object.oid)/required-field/\(fieldSchema.id.rawValue)"
          ))
          continue
        }
      }
      for relationName in object.relations.keys where !relationNames.contains(relationName) {
        losses.append(try loss(
          code: "opendb-unmapped-relation",
          message: "OpenDB relation \(relationName) has no canonical relation mapping.",
          path: "object/\(object.oid)/relation/\(relationName)"
        ))
      }
      let relationsByName = Dictionary(uniqueKeysWithValues: objectMapping.relations.map {
        ($0.relationName, $0.relationID)
      })
      let relationSchemasByID = Dictionary(uniqueKeysWithValues: entitySchema.relations.map {
        ($0.id, $0)
      })
      for (relationName, targetOIDs) in object.relations {
        guard let relationID = relationsByName[relationName],
          let relationSchema = relationSchemasByID[relationID],
          !relationSchema.targetFacets.isEmpty
        else { continue }
        for targetOID in targetOIDs {
          guard let targetKind = kindByOID[targetOID],
            let targetMapping = mappingByKind[targetKind],
            relationSchema.targetFacets.contains(targetMapping.facetID)
          else {
            hasUnrepresentableSemantics = true
            losses.append(try loss(
              code: "opendb-incompatible-relation-target",
              message: "Relation \(relationName) target \(targetOID) violates the canonical target facet contract.",
              path: "object/\(object.oid)/relation/\(relationName)/target/\(targetOID)"
            ))
            continue
          }
        }
      }
      for targetOID in object.relations.values.flatMap({ $0 })
        where mappingByKind[kindByOID[targetOID] ?? ""] == nil
      {
        losses.append(try loss(
          code: "opendb-unmapped-target-kind",
          message: "Relation target \(targetOID) has no canonical object mapping.",
          path: "object/\(object.oid)/relation-target/\(targetOID)"
        ))
      }
      for value in object.properties.values {
        if case .object(let targetOID) = value,
          mappingByKind[kindByOID[targetOID] ?? ""] == nil
        {
          losses.append(try loss(
            code: "opendb-unmapped-property-target-kind",
            message: "Property target \(targetOID) has no canonical object mapping.",
            path: "object/\(object.oid)/property-target/\(targetOID)"
          ))
        }
      }
      acceptedObjects.append((object, objectMapping))
    }

    let report = InteroperabilityReport(
      sourceSystem: .openDB,
      targetSystem: .lsi,
      direction: .importToLSI,
      sourceDigest: document.sourceScopeDigest,
      mappedObjectCount: UInt64(acceptedObjects.count),
      unmappedSemanticCount: UInt64(losses.filter { $0.severity == .error }.count),
      losses: losses
    )
    if hasUnrepresentableSemantics || (requiresSemanticCompleteness && !report.isSemanticallyComplete) {
      throw .semanticLoss(report)
    }

    return OpenDBImportPlan(
      destinationRevision: destination.revision,
      document: document,
      mapping: mapping,
      report: report
    )
  }

  private func loss(
    code: String,
    message: String,
    path: String
  ) throws(OpenDBInteroperabilityError) -> InteroperabilityLoss {
    do {
      return try InteroperabilityLoss(
        systemID: .openDB,
        severity: .error,
        kind: .unmappedObject,
        code: code,
        message: message,
        sourcePath: path
      )
    } catch {
      throw .invalidMapping(error.localizedDescription)
    }
  }
}
