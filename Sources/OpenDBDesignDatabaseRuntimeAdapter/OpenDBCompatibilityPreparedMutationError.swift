enum OpenDBCompatibilityPreparedMutationError: Error, Sendable {
  case contentAddressCollision(
    sourceScopeDigest: String,
    documentDigest: String,
    ordinal: UInt64
  )
}
