import CircuiteFoundation
import Foundation

public struct OpenROADDEFExport: Sendable, Hashable, Codable {
  public let inputRevision: DesignRevisionReference?
  public let data: Data
  public let digest: ContentDigest
  public let report: InteroperabilityReport

  public init(
    inputRevision: DesignRevisionReference?,
    data: Data,
    digest: ContentDigest,
    report: InteroperabilityReport
  ) {
    self.inputRevision = inputRevision
    self.data = data
    self.digest = digest
    self.report = report
  }
}
