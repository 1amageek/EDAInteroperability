import Foundation

public enum OpenROADProcessInteroperabilityError: Error, Sendable, Equatable, LocalizedError {
  case invalidExecutionPlan(String)
  case invalidRunIdentifier(String)
  case invalidInput(label: String, path: String, reason: String)
  case unsafeTclPath(String)
  case outputScopeAlreadyExists(String)
  case fileSystemFailure(path: String, reason: String)
  case processRunnerFailure(
    phase: String,
    reason: String,
    stdoutPath: String,
    stderrPath: String
  )
  case versionProbeFailed(exitCode: Int32, stdoutPath: String, stderrPath: String)
  case unexpectedToolIdentity(String)
  case executionFailed(exitCode: Int32, stdoutPath: String, stderrPath: String)
  case outputMissing(String)
  case inputChangedDuringExecution(String)
  case executableChangedDuringExecution(String)
  case outputChangedDuringImport(String)
  case artifactFailure(String)
  case interoperabilityFailure(String)
  case provenanceFailure(String)

  public var errorDescription: String? {
    switch self {
    case .invalidExecutionPlan(let reason):
      return "Invalid OpenROAD execution plan: \(reason)"
    case .invalidRunIdentifier(let identifier):
      return "Invalid OpenROAD run identifier: \(identifier)"
    case .invalidInput(let label, let path, let reason):
      return "Invalid \(label) at \(path): \(reason)"
    case .unsafeTclPath(let path):
      return "A path cannot be represented safely in the generated Tcl driver: \(path)"
    case .outputScopeAlreadyExists(let path):
      return "The OpenROAD run scope already exists and will not be overwritten: \(path)"
    case .fileSystemFailure(let path, let reason):
      return "OpenROAD artifact I/O failed at \(path): \(reason)"
    case .processRunnerFailure(let phase, let reason, let stdoutPath, let stderrPath):
      return "OpenROAD \(phase) process failed: \(reason). Logs: \(stdoutPath), \(stderrPath)"
    case .versionProbeFailed(let exitCode, let stdoutPath, let stderrPath):
      return "OpenROAD version probe exited with \(exitCode). Logs: \(stdoutPath), \(stderrPath)"
    case .unexpectedToolIdentity(let observation):
      return "The configured executable did not identify itself as OpenROAD: \(observation)"
    case .executionFailed(let exitCode, let stdoutPath, let stderrPath):
      return "OpenROAD exited with \(exitCode). Logs: \(stdoutPath), \(stderrPath)"
    case .outputMissing(let path):
      return "OpenROAD did not produce a non-empty DEF output at \(path)."
    case .inputChangedDuringExecution(let path):
      return "An OpenROAD input changed during execution: \(path)"
    case .executableChangedDuringExecution(let path):
      return "The OpenROAD executable changed during qualification or execution: \(path)"
    case .outputChangedDuringImport(let path):
      return "The OpenROAD output changed while it was being imported: \(path)"
    case .artifactFailure(let reason):
      return "OpenROAD artifact retention failed: \(reason)"
    case .interoperabilityFailure(let reason):
      return "OpenROAD output could not be imported into the canonical physical model: \(reason)"
    case .provenanceFailure(let reason):
      return "OpenROAD execution provenance could not be constructed: \(reason)"
    }
  }
}
