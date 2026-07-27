import CircuiteFoundation
import DesignDatabaseCore

public struct OpenDBObjectMapping: Sendable, Hashable, Codable {
  public let facetID: DesignFacetID
  public let kindID: DesignEntityKindID
  public let objectKind: String
  public let fields: [OpenDBFieldMapping]
  public let relations: [OpenDBRelationMapping]

  public init(
    facetID: DesignFacetID,
    kindID: DesignEntityKindID,
    objectKind: String,
    fields: [OpenDBFieldMapping],
    relations: [OpenDBRelationMapping] = []
  ) throws(OpenDBInteroperabilityError) {
    guard !objectKind.isEmpty,
      objectKind == objectKind.trimmingCharacters(in: .whitespacesAndNewlines)
    else {
      throw .invalidMapping("OpenDB object kind must be a nonempty token.")
    }
    guard Set(fields.map(\.fieldID)).count == fields.count,
      Set(fields.map(\.propertyName)).count == fields.count,
      Set(relations.map(\.relationID)).count == relations.count,
      Set(relations.map(\.relationName)).count == relations.count
    else {
      throw .invalidMapping("Field and relation mappings must be one-to-one within an object kind.")
    }
    self.facetID = facetID
    self.kindID = kindID
    self.objectKind = objectKind
    self.fields = fields
    self.relations = relations
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      facetID: container.decode(DesignFacetID.self, forKey: .facetID),
      kindID: container.decode(DesignEntityKindID.self, forKey: .kindID),
      objectKind: container.decode(String.self, forKey: .objectKind),
      fields: container.decode([OpenDBFieldMapping].self, forKey: .fields),
      relations: container.decode([OpenDBRelationMapping].self, forKey: .relations)
    )
  }

  private enum CodingKeys: String, CodingKey {
    case facetID, kindID, objectKind, fields, relations
  }
}
