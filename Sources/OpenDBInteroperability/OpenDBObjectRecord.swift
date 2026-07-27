import Foundation

public struct OpenDBObjectRecord: Sendable, Hashable, Codable {
  public let oid: String
  public let objectKind: String
  public let properties: [String: OpenDBValue]
  public let relations: [String: Set<String>]

  public init(
    oid: String,
    objectKind: String,
    properties: [String: OpenDBValue] = [:],
    relations: [String: Set<String>] = [:]
  ) throws(OpenDBInteroperabilityError) {
    guard Self.isToken(oid), Self.isToken(objectKind) else {
      throw .invalidDocument("Object OID and kind must be nonempty printable tokens.")
    }
    guard properties.keys.allSatisfy(Self.isToken), relations.keys.allSatisfy(Self.isToken) else {
      throw .invalidDocument("Property and relation names must be nonempty printable tokens.")
    }
    self.oid = oid
    self.objectKind = objectKind
    self.properties = properties
    self.relations = relations
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      oid: container.decode(String.self, forKey: .oid),
      objectKind: container.decode(String.self, forKey: .objectKind),
      properties: container.decode([String: OpenDBValue].self, forKey: .properties),
      relations: container.decode([String: Set<String>].self, forKey: .relations)
    )
  }

  private static func isToken(_ value: String) -> Bool {
    !value.isEmpty && value == value.trimmingCharacters(in: .whitespacesAndNewlines)
      && value.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) }
  }

  private enum CodingKeys: String, CodingKey {
    case oid, objectKind, properties, relations
  }
}
