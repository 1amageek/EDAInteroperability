import DatabaseKit
import DatabaseTypes

@Persistable
public struct OpenDBCompatibilityFacetPage {
  #Directory<OpenDBCompatibilityFacetPage>(
    "design-database",
    "interoperability",
    "opendb-bindings",
    \OpenDBCompatibilityFacetPage.facetID,
    \OpenDBCompatibilityFacetPage.documentDigest,
    "pages",
    layer: .partition
  )

  public var id: String = ""
  public var facetID: String = ""
  public var sourceScopeDigest: String = ""
  public var ordinal: UInt64 = 0
  public var pageCount: UInt64 = 0
  public var documentByteCount: UInt64 = 0
  public var documentDigest: String = ""
  public var payload: ByteString = ByteString()
}
