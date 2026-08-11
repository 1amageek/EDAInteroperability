import CircuiteFoundation
import DesignDatabaseCore

public enum OpenDBCompatibilityFacet: String, Sendable, Hashable, Codable {
  case identityBinding = "interoperability.opendb.identity-binding"

  public var designFacetID: DesignFacetID {
    get throws {
      try DesignFacetID(rawValue: rawValue)
    }
  }
}
