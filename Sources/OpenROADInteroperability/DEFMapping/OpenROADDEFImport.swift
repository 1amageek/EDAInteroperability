import CircuiteFoundation
import PhysicalDesignCore

public struct OpenROADDEFImport: Sendable, Hashable, Codable {
  public let outputRevision: DesignRevisionReference?
  public let snapshot: PhysicalDesignSnapshot
  public let report: InteroperabilityReport

  public init(
    outputRevision: DesignRevisionReference?,
    snapshot: PhysicalDesignSnapshot,
    report: InteroperabilityReport
  ) {
    self.outputRevision = outputRevision
    self.snapshot = snapshot
    self.report = report
  }
}
