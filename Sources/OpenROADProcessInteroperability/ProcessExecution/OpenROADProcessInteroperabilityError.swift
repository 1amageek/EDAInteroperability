import Foundation
import CircuiteFoundation
import SignoffToolSupport

public enum OpenROADProcessInteroperabilityError: Error, Sendable, Equatable, LocalizedError {
  case semanticLoss(InteroperabilityReport)
  case resultRetentionFailed(phase: String, result: TimedProcessResult, stdoutPath: String, stderrPath: String, reason: String)
  case runnerRefused(phase: String, cause: TimedProcessError)
  case outputByteBudgetExceeded(limit: UInt64, requested: UInt64)
  case ownedProcessFailure(phase: String, failure: TimedProcessFailure, stdoutPath: String, stderrPath: String, retentionFailure: String?)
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
    case .semanticLoss(let report):
      return "OpenROAD DEF reimport refused \(report.unmappedSemanticCount) semantic items."
    case .resultRetentionFailed(let phase, let result, _, _, let reason):
      return "OpenROAD \(phase) exit \(result.exitCode) log retention failed: \(reason)"
    case .runnerRefused(let phase, let cause):
      return "OpenROAD \(phase) runner refused: \(cause)"
    case .outputByteBudgetExceeded(let limit, let requested):
      return "OpenROAD output DEF exceeded byte budget \(limit): \(requested)"
    case .ownedProcessFailure(let phase, let failure, _, _, let retentionFailure):
      return "OpenROAD \(phase) process failed: \(failure.cause)" + (retentionFailure.map { "; \($0)" } ?? "")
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
