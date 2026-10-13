import CircuiteFoundation
import DesignDatabaseCore

public struct OpenDBImportPlan: Sendable, Hashable {
  public let destinationRevision: DesignRevisionReference
  public let document: OpenDBDocument
  public let mapping: OpenDBSchemaMapping
  public let report: InteroperabilityReport

  init(
    destinationRevision: DesignRevisionReference,
    document: OpenDBDocument,
    mapping: OpenDBSchemaMapping,
    report: InteroperabilityReport
  ) {
    self.destinationRevision = destinationRevision
    self.document = document
    self.mapping = mapping
    self.report = report
  }

  public func apply(
    to transaction: inout DesignTransaction
  ) throws(DesignDatabaseError) -> OpenDBImportResult {
    guard transaction.baseRevision == destinationRevision else {
      throw .invalidQuery(
        "OpenDB import plan targets revision \(destinationRevision.revisionID), not \(transaction.baseRevision.revisionID)."
      )
    }
    let mappingByKind = Dictionary(uniqueKeysWithValues: mapping.objects.map {
      ($0.objectKind, $0)
    })
    let acceptedObjects = document.objects.compactMap { object -> (OpenDBObjectRecord, OpenDBObjectMapping)? in
      guard let objectMapping = mappingByKind[object.objectKind] else { return nil }
      return (object, objectMapping)
    }
    var entityIDsByOID: [String: DesignEntityID] = [:]
    for (object, objectMapping) in acceptedObjects {
      entityIDsByOID[object.oid] = try transaction.createEntity(
        facet: objectMapping.facetID,
        kind: objectMapping.kindID
      )
    }
    for (object, objectMapping) in acceptedObjects {
      guard let entityID = entityIDsByOID[object.oid] else {
        throw .corruption("Prepared OpenDB object was not allocated.")
      }
      let key = DesignEntityKey(
        databaseID: transaction.baseRevision.databaseID,
        entityID: entityID
      )
      let fieldsByProperty = Dictionary(uniqueKeysWithValues: objectMapping.fields.map {
        ($0.propertyName, $0.fieldID)
      })
      for (propertyName, value) in object.properties {
        guard let fieldID = fieldsByProperty[propertyName] else { continue }
        try transaction.setField(
          entity: key,
          field: fieldID,
          value: try value.designValue(
            databaseID: transaction.baseRevision.databaseID,
            objectIDs: entityIDsByOID
          )
        )
      }
      let relationsByName = Dictionary(uniqueKeysWithValues: objectMapping.relations.map {
        ($0.relationName, $0.relationID)
      })
      for (relationName, targetOIDs) in object.relations {
        guard let relationID = relationsByName[relationName] else { continue }
        try transaction.replaceRelation(
          entity: key,
          relation: relationID,
          targets: Set(targetOIDs.compactMap { entityIDsByOID[$0] })
        )
      }
    }
    return OpenDBImportResult(entityIDsByOID: entityIDsByOID, report: report)
  }
}
