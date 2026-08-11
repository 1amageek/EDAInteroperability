import CircuiteFoundation

struct OpenDBValidatedMutationCapsule: Sendable, Codable {
  static let currentSchemaVersion = 1

  let schemaVersion: Int
  let canonicalData: [UInt8]
  let sourceScopeDigest: ContentDigest

  init(
    canonicalData: [UInt8],
    sourceScopeDigest: ContentDigest
  ) {
    self.schemaVersion = Self.currentSchemaVersion
    self.canonicalData = canonicalData
    self.sourceScopeDigest = sourceScopeDigest
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
    guard schemaVersion == Self.currentSchemaVersion else {
      throw DecodingError.dataCorruptedError(
        forKey: .schemaVersion,
        in: container,
        debugDescription: "Unsupported OpenDB validated capsule schema."
      )
    }
    self.schemaVersion = schemaVersion
    self.canonicalData = try container.decode([UInt8].self, forKey: .canonicalData)
    self.sourceScopeDigest = try container.decode(
      ContentDigest.self,
      forKey: .sourceScopeDigest
    )
  }

  private enum CodingKeys: String, CodingKey {
    case schemaVersion
    case canonicalData
    case sourceScopeDigest
  }
}
