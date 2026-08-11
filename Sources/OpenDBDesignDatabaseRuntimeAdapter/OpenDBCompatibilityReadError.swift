public enum OpenDBCompatibilityReadError: Error, Sendable, Hashable {
  case invalidBudget
  case snapshotImplementationUnavailable
  case facetRootUnavailable
  case pageBudgetExceeded(limit: Int)
  case byteBudgetExceeded(limit: UInt64, requested: UInt64)
  case invalidStoredPage(reason: String)
  case digestMismatch
}
