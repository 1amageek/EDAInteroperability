import CircuiteFoundation

public struct OpenDBCompatibilityBindingSet: Sendable, Hashable, Codable {
  public static let currentSchemaVersion = 1

  public let schemaVersion: Int
  public let sourceScopeDigest: ContentDigest
  public let sourceArtifact: ArtifactReference
  public let bindings: [OpenDBCompatibilityBinding]

  public init(
    sourceScopeDigest: ContentDigest,
    sourceArtifact: ArtifactReference,
    bindings: [OpenDBCompatibilityBinding]
  ) throws(OpenDBDesignDatabaseSchemaError) {
    guard sourceArtifact.descriptor.role == .input else {
      throw .invalidSourceArtifact
    }
    guard !bindings.isEmpty else {
      throw .emptyBindingSet
    }
    let ordered = bindings.sorted(by: Self.precedes)
    guard ordered == bindings else {
      throw .nonCanonicalOrdering
    }
    var sourceOIDs = Set<String>()
    var canonicalObjects = Set<CanonicalObjectKey>()
    for binding in bindings {
      guard sourceOIDs.insert(binding.sourceOID).inserted else {
        throw .duplicateSourceOID(binding.sourceOID)
      }
      let key = CanonicalObjectKey(
        facetID: binding.canonicalFacetID,
        kind: binding.canonicalObjectKind,
        id: binding.canonicalObjectID
      )
      guard canonicalObjects.insert(key).inserted else {
        throw .duplicateCanonicalObject(
          facetID: binding.canonicalFacetID,
          kind: binding.canonicalObjectKind,
          id: binding.canonicalObjectID
        )
      }
    }
    schemaVersion = Self.currentSchemaVersion
    self.sourceScopeDigest = sourceScopeDigest
    self.sourceArtifact = sourceArtifact
    self.bindings = bindings
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
    guard schemaVersion == Self.currentSchemaVersion else {
      throw OpenDBDesignDatabaseSchemaError.unsupportedSchemaVersion(
        schemaVersion
      )
    }
    try self.init(
      sourceScopeDigest: container.decode(
        ContentDigest.self,
        forKey: .sourceScopeDigest
      ),
      sourceArtifact: container.decode(
        ArtifactReference.self,
        forKey: .sourceArtifact
      ),
      bindings: container.decode(
        [OpenDBCompatibilityBinding].self,
        forKey: .bindings
      )
    )
  }

  public static func canonicalized(
    sourceScopeDigest: ContentDigest,
    sourceArtifact: ArtifactReference,
    bindings: [OpenDBCompatibilityBinding]
  ) throws(OpenDBDesignDatabaseSchemaError) -> Self {
    try Self(
      sourceScopeDigest: sourceScopeDigest,
      sourceArtifact: sourceArtifact,
      bindings: bindings.sorted(by: precedes)
    )
  }

  private static func precedes(
    _ lhs: OpenDBCompatibilityBinding,
    _ rhs: OpenDBCompatibilityBinding
  ) -> Bool {
    if lhs.sourceOID != rhs.sourceOID {
      return lhs.sourceOID < rhs.sourceOID
    }
    if lhs.sourceObjectKind != rhs.sourceObjectKind {
      return lhs.sourceObjectKind < rhs.sourceObjectKind
    }
    if lhs.canonicalFacetID != rhs.canonicalFacetID {
      return lhs.canonicalFacetID.rawValue < rhs.canonicalFacetID.rawValue
    }
    if lhs.canonicalObjectKind != rhs.canonicalObjectKind {
      return lhs.canonicalObjectKind < rhs.canonicalObjectKind
    }
    return lhs.canonicalObjectID < rhs.canonicalObjectID
  }

  private struct CanonicalObjectKey: Hashable {
    let facetID: DesignFacetID
    let kind: String
    let id: String
  }
}
