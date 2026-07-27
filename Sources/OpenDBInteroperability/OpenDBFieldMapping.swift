import DesignDatabaseCore

public struct OpenDBFieldMapping: Sendable, Hashable, Codable {
  public let fieldID: DesignFieldID
  public let propertyName: String

  public init(
    fieldID: DesignFieldID,
    propertyName: String
  ) throws(OpenDBInteroperabilityError) {
    guard !propertyName.isEmpty,
      propertyName == propertyName.trimmingCharacters(in: .whitespacesAndNewlines)
    else {
      throw .invalidMapping("OpenDB property name must be a nonempty token.")
    }
    self.fieldID = fieldID
    self.propertyName = propertyName
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      fieldID: container.decode(DesignFieldID.self, forKey: .fieldID),
      propertyName: container.decode(String.self, forKey: .propertyName)
    )
  }

  private enum CodingKeys: String, CodingKey { case fieldID, propertyName }
}
