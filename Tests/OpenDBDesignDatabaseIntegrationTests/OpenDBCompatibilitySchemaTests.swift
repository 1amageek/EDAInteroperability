import CircuiteFoundation
import OpenDBDesignDatabaseSchema
import Testing

@Suite("OpenDB compatibility schema")
struct OpenDBCompatibilitySchemaTests {
  @Test("canonical binding order and source scope survive encoding")
  func canonicalRoundTrip() throws {
    let fixture = try makeBindingSet()
    let encoded = try OpenDBCompatibilityCanonicalCodec.encode(fixture)
    let decoded = try OpenDBCompatibilityCanonicalCodec.decode(encoded)

    #expect(decoded == fixture)
    #expect(decoded.bindings.map(\.sourceOID) == ["10", "20"])
  }

  @Test("duplicate scoped OIDs are rejected")
  func duplicateOIDRejected() throws {
    let first = try binding(oid: "10", objectID: "block-a")
    let second = try binding(oid: "10", objectID: "block-b")

    #expect(throws: OpenDBDesignDatabaseSchemaError.self) {
      _ = try OpenDBCompatibilityBindingSet.canonicalized(
        sourceScopeDigest: digest("scope"),
        sourceArtifact: sourceArtifact(),
        bindings: [first, second]
      )
    }
  }

  func makeBindingSet() throws -> OpenDBCompatibilityBindingSet {
    try OpenDBCompatibilityBindingSet.canonicalized(
      sourceScopeDigest: digest("scope"),
      sourceArtifact: sourceArtifact(),
      bindings: [
        binding(oid: "20", objectID: "block-b"),
        binding(oid: "10", objectID: "block-a"),
      ]
    )
  }

  func binding(
    oid: String,
    objectID: String
  ) throws -> OpenDBCompatibilityBinding {
    try OpenDBCompatibilityBinding(
      sourceOID: oid,
      sourceObjectKind: "dbBlock",
      canonicalFacetID: DesignFacetID(rawValue: "physical.floorplan"),
      canonicalObjectKind: "block",
      canonicalObjectID: objectID,
      canonicalObjectContentDigest: digest("object-\(objectID)")
    )
  }

  func sourceArtifact() throws -> ArtifactReference {
    try ArtifactReference(
      digest: digest("source-artifact"),
      byteCount: 128,
      descriptor: ArtifactDescriptor(
        role: .input,
        kind: .other,
        format: .json
      )
    )
  }

  func digest(_ value: String) throws -> ContentDigest {
    try OpenDBCompatibilityDigesting.sha256(Array(value.utf8))
  }
}
