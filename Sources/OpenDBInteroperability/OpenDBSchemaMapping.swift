public struct OpenDBSchemaMapping: Sendable, Hashable, Codable {
  public let objects: [OpenDBObjectMapping]

  public init(objects: [OpenDBObjectMapping]) throws(OpenDBInteroperabilityError) {
    guard !objects.isEmpty else { throw .invalidMapping("At least one object mapping is required.") }
    guard Set(objects.map(\.objectKind)).count == objects.count else {
      throw .invalidMapping("OpenDB object kinds must map to exactly one canonical kind.")
    }
    let canonicalKinds = objects.map { "\($0.facetID.rawValue)/\($0.kindID.rawValue)" }
    guard Set(canonicalKinds).count == canonicalKinds.count else {
      throw .invalidMapping("Canonical facet/kind pairs must map to exactly one OpenDB object kind.")
    }
    self.objects = objects.sorted { $0.objectKind < $1.objectKind }
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.singleValueContainer()
    try self.init(objects: container.decode([OpenDBObjectMapping].self))
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(objects)
  }
}
