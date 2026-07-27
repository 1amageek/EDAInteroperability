import CircuiteFoundation
import DesignDatabaseCore

public enum OpenDBValue: Sendable, Hashable, Codable {
  case signed(Int64)
  case unsigned(UInt64)
  case real(Double)
  case boolean(Bool)
  case string(String)
  case digest(ContentDigest)
  case object(String)

  init(_ value: DesignValue) {
    switch value {
    case .signed(let value): self = .signed(value)
    case .unsigned(let value): self = .unsigned(value)
    case .real(let value): self = .real(value)
    case .boolean(let value): self = .boolean(value)
    case .string(let value): self = .string(value)
    case .digest(let value): self = .digest(value)
    case .entity(let value): self = .object(value.entityID.description)
    }
  }

  var designValueKind: DesignValueKind {
    switch self {
    case .signed: .signed
    case .unsigned: .unsigned
    case .real: .real
    case .boolean: .boolean
    case .string: .string
    case .digest: .digest
    case .object: .entity
    }
  }

  var hasValidPayload: Bool {
    if case .real(let value) = self { return value.isFinite }
    return true
  }

  func designValue(
    databaseID: DesignDatabaseID,
    objectIDs: [String: DesignEntityID]
  ) throws(DesignDatabaseError) -> DesignValue {
    switch self {
    case .signed(let value): return .signed(value)
    case .unsigned(let value): return .unsigned(value)
    case .real(let value):
      guard value.isFinite else { throw .invalidQuery("OpenDB real property values must be finite.") }
      return .real(value)
    case .boolean(let value): return .boolean(value)
    case .string(let value): return .string(value)
    case .digest(let value): return .digest(value)
    case .object(let oid):
      guard let entityID = objectIDs[oid] else {
        throw .invalidQuery("OpenDB property refers to unknown object \(oid).")
      }
      return .entity(DesignEntityKey(databaseID: databaseID, entityID: entityID))
    }
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    switch try container.decode(Kind.self, forKey: .kind) {
    case .signed: self = .signed(try container.decode(Int64.self, forKey: .signed))
    case .unsigned: self = .unsigned(try container.decode(UInt64.self, forKey: .unsigned))
    case .real:
      let value = try container.decode(Double.self, forKey: .real)
      guard value.isFinite else {
        throw OpenDBInteroperabilityError.invalidDocument("Real property values must be finite.")
      }
      self = .real(value)
    case .boolean: self = .boolean(try container.decode(Bool.self, forKey: .boolean))
    case .string: self = .string(try container.decode(String.self, forKey: .string))
    case .digest: self = .digest(try container.decode(ContentDigest.self, forKey: .digest))
    case .object: self = .object(try container.decode(String.self, forKey: .object))
    }
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    switch self {
    case .signed(let value):
      try container.encode(Kind.signed, forKey: .kind)
      try container.encode(value, forKey: .signed)
    case .unsigned(let value):
      try container.encode(Kind.unsigned, forKey: .kind)
      try container.encode(value, forKey: .unsigned)
    case .real(let value):
      guard value.isFinite else {
        throw OpenDBInteroperabilityError.invalidDocument("Real property values must be finite.")
      }
      try container.encode(Kind.real, forKey: .kind)
      try container.encode(value, forKey: .real)
    case .boolean(let value):
      try container.encode(Kind.boolean, forKey: .kind)
      try container.encode(value, forKey: .boolean)
    case .string(let value):
      try container.encode(Kind.string, forKey: .kind)
      try container.encode(value, forKey: .string)
    case .digest(let value):
      try container.encode(Kind.digest, forKey: .kind)
      try container.encode(value, forKey: .digest)
    case .object(let value):
      try container.encode(Kind.object, forKey: .kind)
      try container.encode(value, forKey: .object)
    }
  }

  private enum Kind: String, Codable {
    case signed, unsigned, real, boolean, string, digest, object
  }

  private enum CodingKeys: String, CodingKey {
    case kind, signed, unsigned, real, boolean, string, digest, object
  }
}
