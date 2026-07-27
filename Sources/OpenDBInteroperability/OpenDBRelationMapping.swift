import DesignDatabaseCore

public struct OpenDBRelationMapping: Sendable, Hashable, Codable {
  public let relationID: DesignRelationKindID
  public let relationName: String

  public init(
    relationID: DesignRelationKindID,
    relationName: String
  ) throws(OpenDBInteroperabilityError) {
    guard !relationName.isEmpty,
      relationName == relationName.trimmingCharacters(in: .whitespacesAndNewlines)
    else {
      throw .invalidMapping("OpenDB relation name must be a nonempty token.")
    }
    self.relationID = relationID
    self.relationName = relationName
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      relationID: container.decode(DesignRelationKindID.self, forKey: .relationID),
      relationName: container.decode(String.self, forKey: .relationName)
    )
  }

  private enum CodingKeys: String, CodingKey { case relationID, relationName }
}
