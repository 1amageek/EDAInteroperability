import SignoffToolSupport

public protocol OpenROADProcessExecuting: Sendable {
  func execute(
    _ request: OpenROADProcessRequest,
    control: TimedProcessControl?
  ) async throws -> OpenROADProcessResult
}
