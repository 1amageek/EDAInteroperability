import CircuiteFoundation
import DesignDatabaseCore

public enum OpenDBDesignDatabaseSchema {
  public static let adapterVersion = "1.0.0"
  public static let bindingManifest = """
  lsi.opendb-design-database-schema/v1
  responsibility=compatibility-identity-binding-only
  entity=OpenDBCompatibilityFacetPage
  directory=design-database/interoperability/opendb-bindings/{facetID}/{documentDigest}/pages
  fields=id,facetID,sourceScopeDigest,ordinal,pageCount,documentByteCount,documentDigest,payload
  facets=interoperability.opendb.identity-binding
  canonicalDesignState=false
  externalObjectPayload=false
  identity=source-scope-digest+opaque-oid+canonical-object-content-digest
  pageByteCount=65536
  """

  public static var schemaID: DesignSchemaID {
    get throws {
      try DesignSchemaID(rawValue: "lsi.interoperability.opendb")
    }
  }
}
