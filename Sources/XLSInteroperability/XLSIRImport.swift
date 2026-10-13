import CircuiteFoundation
import LogicIR
import LogicDesignSerialization

public struct XLSIRImport: Sendable, Hashable, Codable {
  public let inputRevision: DesignRevisionReference?
  public let design: LogicDataflowDesign
  public let sourceDigest: ContentDigest
  public let canonicalDigest: ContentDigest
  public let report: InteroperabilityReport

  public init(
    inputRevision: DesignRevisionReference?,
    design: LogicDataflowDesign,
    sourceDigest: ContentDigest,
    canonicalDigest: ContentDigest,
    report: InteroperabilityReport
  ) {
    self.inputRevision = inputRevision
    self.design = design
    self.sourceDigest = sourceDigest
    self.canonicalDigest = canonicalDigest
    self.report = report
  }
}
