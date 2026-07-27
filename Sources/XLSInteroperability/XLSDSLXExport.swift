import CircuiteFoundation

public struct XLSDSLXExport: Sendable, Hashable, Codable {
  public let inputRevision: DesignRevisionReference?
  public let source: String
  public let sourceDigest: ContentDigest
  public let report: InteroperabilityReport

  public init(
    inputRevision: DesignRevisionReference?,
    source: String,
    sourceDigest: ContentDigest,
    report: InteroperabilityReport
  ) {
    self.inputRevision = inputRevision
    self.source = source
    self.sourceDigest = sourceDigest
    self.report = report
  }
}
