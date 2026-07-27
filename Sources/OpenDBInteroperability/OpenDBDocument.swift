import CircuiteFoundation

public struct OpenDBDocument: Sendable, Hashable, Codable {
  public let sourceRevision: DesignRevisionReference?
  public let sourceScopeDigest: ContentDigest
  public let objects: [OpenDBObjectRecord]

  public init(
    sourceRevision: DesignRevisionReference?,
    sourceScopeDigest: ContentDigest,
    objects: [OpenDBObjectRecord]
  ) throws(OpenDBInteroperabilityError) {
    let objectIDs = objects.map(\.oid)
    guard Set(objectIDs).count == objectIDs.count else {
      throw .invalidDocument("Object OIDs must be unique within one source scope.")
    }
    let available = Set(objectIDs)
    for object in objects {
      for target in object.relations.values.flatMap({ $0 }) where !available.contains(target) {
        throw .invalidDocument("Object \(object.oid) refers to unavailable object \(target).")
      }
    }
    self.sourceRevision = sourceRevision
    self.sourceScopeDigest = sourceScopeDigest
    self.objects = objects.sorted { $0.oid < $1.oid }
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      sourceRevision: container.decodeIfPresent(DesignRevisionReference.self, forKey: .sourceRevision),
      sourceScopeDigest: container.decode(ContentDigest.self, forKey: .sourceScopeDigest),
      objects: container.decode([OpenDBObjectRecord].self, forKey: .objects)
    )
  }

  private enum CodingKeys: String, CodingKey {
    case sourceRevision, sourceScopeDigest, objects
  }
}
