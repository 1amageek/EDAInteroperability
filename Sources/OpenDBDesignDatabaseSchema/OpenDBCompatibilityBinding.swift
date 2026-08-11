import CircuiteFoundation

public struct OpenDBCompatibilityBinding: Sendable, Hashable, Codable {
  public let sourceOID: String
  public let sourceObjectKind: String
  public let canonicalFacetID: DesignFacetID
  public let canonicalObjectKind: String
  public let canonicalObjectID: String
  public let canonicalObjectContentDigest: ContentDigest

  public init(
    sourceOID: String,
    sourceObjectKind: String,
    canonicalFacetID: DesignFacetID,
    canonicalObjectKind: String,
    canonicalObjectID: String,
    canonicalObjectContentDigest: ContentDigest
  ) throws(OpenDBDesignDatabaseSchemaError) {
    guard Self.isNonempty(sourceOID) else {
      throw .invalidSourceOID(sourceOID)
    }
    guard Self.isNonempty(sourceObjectKind) else {
      throw .invalidSourceObjectKind(sourceObjectKind)
    }
    guard Self.isNonempty(canonicalObjectKind),
          Self.isNonempty(canonicalObjectID) else {
      throw .invalidCanonicalObjectIdentity(
        kind: canonicalObjectKind,
        id: canonicalObjectID
      )
    }
    self.sourceOID = sourceOID
    self.sourceObjectKind = sourceObjectKind
    self.canonicalFacetID = canonicalFacetID
    self.canonicalObjectKind = canonicalObjectKind
    self.canonicalObjectID = canonicalObjectID
    self.canonicalObjectContentDigest = canonicalObjectContentDigest
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      sourceOID: container.decode(String.self, forKey: .sourceOID),
      sourceObjectKind: container.decode(String.self, forKey: .sourceObjectKind),
      canonicalFacetID: container.decode(
        DesignFacetID.self,
        forKey: .canonicalFacetID
      ),
      canonicalObjectKind: container.decode(
        String.self,
        forKey: .canonicalObjectKind
      ),
      canonicalObjectID: container.decode(
        String.self,
        forKey: .canonicalObjectID
      ),
      canonicalObjectContentDigest: container.decode(
        ContentDigest.self,
        forKey: .canonicalObjectContentDigest
      )
    )
  }

  private static func isNonempty(_ value: String) -> Bool {
    value.contains { !$0.isWhitespace }
  }
}
