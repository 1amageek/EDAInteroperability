public struct OpenDBCompatibilityReadBudget: Sendable, Hashable {
  public let maximumPageCount: Int
  public let pageFetchLimit: Int
  public let maximumDocumentByteCount: UInt64

  public init(
    maximumPageCount: Int = 4_096,
    pageFetchLimit: Int = 64,
    maximumDocumentByteCount: UInt64 = 64 * 1_024 * 1_024
  ) throws(OpenDBCompatibilityReadError) {
    guard maximumPageCount > 0,
          pageFetchLimit > 0,
          pageFetchLimit <= maximumPageCount,
          maximumDocumentByteCount > 0 else {
      throw OpenDBCompatibilityReadError.invalidBudget
    }
    self.maximumPageCount = maximumPageCount
    self.pageFetchLimit = pageFetchLimit
    self.maximumDocumentByteCount = maximumDocumentByteCount
  }

  var runtimeReadCount: UInt64 {
    get throws {
      let (value, overflow) = maximumPageCount.addingReportingOverflow(
        pageFetchLimit
      )
      guard !overflow, let count = UInt64(exactly: value) else {
        throw OpenDBCompatibilityReadError.invalidBudget
      }
      return count
    }
  }
}
