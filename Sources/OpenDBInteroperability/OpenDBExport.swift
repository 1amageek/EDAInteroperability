import CircuiteFoundation

public struct OpenDBExport: Sendable, Hashable, Codable {
  public let document: OpenDBDocument
  public let report: InteroperabilityReport

  public init(document: OpenDBDocument, report: InteroperabilityReport) {
    self.document = document
    self.report = report
  }
}
