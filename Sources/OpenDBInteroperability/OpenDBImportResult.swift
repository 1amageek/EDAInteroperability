import CircuiteFoundation

public struct OpenDBImportResult: Sendable, Hashable, Codable {
  public let entityIDsByOID: [String: DesignEntityID]
  public let report: InteroperabilityReport

  public init(
    entityIDsByOID: [String: DesignEntityID],
    report: InteroperabilityReport
  ) {
    self.entityIDsByOID = entityIDsByOID
    self.report = report
  }
}
