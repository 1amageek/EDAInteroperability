import CircuiteFoundation
import DesignDatabaseCore
import DesignDatabaseNative
import OpenDBInteroperability
import Testing

@Suite
struct OpenDBDesignDatabaseAdapterTests {
  @Test
  func exactSnapshotRoundTripsThroughNeutralOpenDBDocument() async throws {
    let fixture = try makeFixture()
    let first = try await makeProvider(scopeLow: 1).create(fixture.request)
    let firstRoot = try await first.resolve(.named(.main))
    let created = try await first.withTransaction(
      from: firstRoot,
      options: try DesignTransactionOptions()
    ) { (transaction: inout DesignTransaction) throws(DesignDatabaseError) -> DesignEntityID in
      let entity = try transaction.createEntity(facet: fixture.facet, kind: fixture.kind)
      try transaction.setField(
        entity: DesignEntityKey(databaseID: firstRoot.databaseID, entityID: entity),
        field: fixture.nameField,
        value: .string("top")
      )
      return entity
    }
    let snapshot = try await first.snapshot(at: created.candidateRevision)
    let adapter = OpenDBDesignDatabaseAdapter()
    let exported = try adapter.export(snapshot: snapshot, mapping: fixture.mapping)
    #expect(exported.report.isSemanticallyComplete)
    #expect(exported.document.sourceRevision == created.candidateRevision)

    let second = try await makeProvider(scopeLow: 2).create(fixture.request)
    let secondRoot = try await second.resolve(.named(.main))
    let secondSnapshot = try await second.snapshot(at: secondRoot)
    let plan = try adapter.prepareImport(
      exported.document,
      into: secondSnapshot,
      mapping: fixture.mapping
    )
    let imported = try await second.withTransaction(
      from: secondRoot,
      options: try DesignTransactionOptions()
    ) { (transaction: inout DesignTransaction) throws(DesignDatabaseError) -> OpenDBImportResult in
      try plan.apply(to: &transaction)
    }
    let importedSnapshot = try await second.snapshot(at: imported.candidateRevision)
    let importedID = try #require(imported.value.entityIDsByOID.values.first)
    let importedRecord = try importedSnapshot.entity(
      DesignEntityKey(databaseID: secondRoot.databaseID, entityID: importedID)
    )
    #expect(importedRecord.fields[fixture.nameField] == DesignValue.string("top"))
    try await first.close()
    try await second.close()
  }

  @Test
  func unknownPropertyFailsBeforeTransactionMutation() async throws {
    let fixture = try makeFixture()
    let database = try await makeProvider(scopeLow: 3).create(fixture.request)
    let root = try await database.resolve(.named(.main))
    let scope = try ContentDigest(
      algorithm: .sha256,
      hexadecimalValue: String(repeating: "a", count: 64)
    )
    let document = try OpenDBDocument(
      sourceRevision: nil,
      sourceScopeDigest: scope,
      objects: [
        try OpenDBObjectRecord(
          oid: "1",
          objectKind: "dbBlock",
          properties: ["unknown": .string("value")]
        )
      ]
    )
    let snapshot = try await database.snapshot(at: root)

    #expect(throws: OpenDBInteroperabilityError.self) {
      _ = try OpenDBDesignDatabaseAdapter().prepareImport(
        document,
        into: snapshot,
        mapping: fixture.mapping
      )
    }
    #expect(try await database.resolve(.named(.main)) == root)
    try await database.close()
  }

  @Test
  func incompatibleMappedValueFailsDuringPreflight() async throws {
    let fixture = try makeFixture()
    let database = try await makeProvider(scopeLow: 4).create(fixture.request)
    let root = try await database.resolve(.named(.main))
    let snapshot = try await database.snapshot(at: root)
    let scope = try ContentDigest(
      algorithm: .sha256,
      hexadecimalValue: String(repeating: "c", count: 64)
    )
    let document = try OpenDBDocument(
      sourceRevision: nil,
      sourceScopeDigest: scope,
      objects: [
        try OpenDBObjectRecord(
          oid: "1",
          objectKind: "dbBlock",
          properties: ["name": .unsigned(7)]
        )
      ]
    )

    #expect(throws: OpenDBInteroperabilityError.self) {
      _ = try OpenDBDesignDatabaseAdapter().prepareImport(
        document,
        into: snapshot,
        mapping: fixture.mapping
      )
    }
    #expect(try await database.resolve(.named(.main)) == root)
    try await database.close()
  }

  private func makeFixture() throws -> Fixture {
    let facet = try DesignFacetID(rawValue: "physical")
    let kind = try DesignEntityKindID(rawValue: "block")
    let nameField = try DesignFieldID(rawValue: "name")
    let digest = try ContentDigest(
      algorithm: .sha256,
      hexadecimalValue: String(repeating: "b", count: 64)
    )
    let descriptor = try DesignSchemaDescriptor(
      schemaID: DesignSchemaID(rawValue: "lsi.physical.block"),
      facetID: facet,
      version: .v1,
      canonicalDigest: digest
    )
    let entity = try DesignEntitySchema(
      kindID: kind,
      fields: [
        DesignFieldSchema(id: nameField, valueKind: .string, isRequired: true)
      ],
      relations: []
    )
    let schema = try DesignFacetSchema(
      descriptor: descriptor,
      entities: [entity],
      indexes: []
    )
    let mapping = try OpenDBSchemaMapping(objects: [
      try OpenDBObjectMapping(
        facetID: facet,
        kindID: kind,
        objectKind: "dbBlock",
        fields: [try OpenDBFieldMapping(fieldID: nameField, propertyName: "name")]
      )
    ])
    return Fixture(
      facet: facet,
      kind: kind,
      nameField: nameField,
      request: DesignReferenceDatabaseCreateRequest(
        schemas: [schema],
        capabilities: try DesignCapabilitySet([])
      ),
      mapping: mapping
    )
  }

  private func makeProvider(
    scopeLow: UInt64
  ) throws -> NativeDesignDatabaseProvider {
    let subjectScopeID = try DesignAuthorizationSubjectScopeID(
      high: 0x4f50454e4442,
      low: scopeLow
    )
    return NativeDesignDatabaseProvider(
      authorizationSubjectScopeID: subjectScopeID,
      grantedAuthorization: DesignDatabaseAuthorizationGrantSet(
        DesignDatabaseAuthorizationGrant.allCases
      )
    )
  }

  private struct Fixture: Sendable {
    let facet: DesignFacetID
    let kind: DesignEntityKindID
    let nameField: DesignFieldID
    let request: DesignReferenceDatabaseCreateRequest
    let mapping: OpenDBSchemaMapping
  }
}
