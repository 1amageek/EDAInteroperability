import CircuiteFoundation

public enum OpenDBDesignDatabaseSchemaError: Error, Sendable, Hashable {
  case invalidSourceOID(String)
  case invalidSourceObjectKind(String)
  case invalidCanonicalObjectIdentity(kind: String, id: String)
  case invalidSourceArtifact
  case emptyBindingSet
  case duplicateSourceOID(String)
  case duplicateCanonicalObject(
    facetID: DesignFacetID,
    kind: String,
    id: String
  )
  case unsupportedSchemaVersion(Int)
  case nonCanonicalOrdering
  case encodingFailed(reason: String)
  case decodingFailed(reason: String)
  case nonCanonicalPayload
  case invalidPageByteCount(Int)
  case pageCountOverflow
  case invalidStoredPage(reason: String)
  case readBudgetExceeded(limit: UInt64, requested: UInt64)
}
