public protocol OpenROADProcessExecuting: Sendable {
  func execute(
    _ request: OpenROADProcessRequest,
    cancellationCheck: (@Sendable () async throws -> Bool)?
  ) async throws -> OpenROADProcessResult
}
