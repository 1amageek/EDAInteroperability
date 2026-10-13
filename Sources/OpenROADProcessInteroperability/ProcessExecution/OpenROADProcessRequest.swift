import CircuiteFoundation
import Foundation

public struct OpenROADProcessRequest: Sendable {
  public let maximumOutputDEFByteCount: UInt64
  public let executionPlan: InteroperabilityExecutionPlan
  public let executableURL: URL
  public let technologyLEFURL: URL
  public let libraryLEFURLs: [URL]
  public let inputDEFURL: URL
  public let outputDirectoryURL: URL
  public let runIdentifier: String
  public let environment: [String: String]?
  public let requiresSemanticCompleteness: Bool

  public init(
    maximumOutputDEFByteCount: UInt64,
    executionPlan: InteroperabilityExecutionPlan,
    executableURL: URL,
    technologyLEFURL: URL,
    libraryLEFURLs: [URL],
    inputDEFURL: URL,
    outputDirectoryURL: URL,
    runIdentifier: String,
    environment: [String: String]? = nil,
    requiresSemanticCompleteness: Bool = true
  ) throws {
    guard maximumOutputDEFByteCount > 0, maximumOutputDEFByteCount < UInt64(Int.max) else {
      throw OpenROADProcessInteroperabilityError.invalidInput(
        label: "output DEF byte budget", path: "configuration", reason: "A positive Int-representable bound is required.")
    }
    self.maximumOutputDEFByteCount = maximumOutputDEFByteCount
    guard executionPlan.backend == .external(.openROAD) else {
      throw OpenROADProcessInteroperabilityError.invalidExecutionPlan(
        "The process boundary accepts only the external OpenROAD backend."
      )
    }
    guard Self.isSafePathComponent(runIdentifier) else {
      throw OpenROADProcessInteroperabilityError.invalidRunIdentifier(runIdentifier)
    }
    guard !libraryLEFURLs.isEmpty else {
      throw OpenROADProcessInteroperabilityError.invalidInput(
        label: "library LEF",
        path: "<empty>",
        reason: "At least one library LEF is required."
      )
    }
    if let environment {
      for (key, value) in environment {
        guard !key.isEmpty,
              !key.contains("="),
              !key.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              !value.unicodeScalars.contains(where: { $0.value == 0 }) else {
          throw OpenROADProcessInteroperabilityError.invalidInput(
            label: "environment",
            path: key,
            reason: "Environment names must be non-empty and values must not contain NUL."
          )
        }
      }
    }
    self.executionPlan = executionPlan
    self.executableURL = executableURL
    self.technologyLEFURL = technologyLEFURL
    self.libraryLEFURLs = libraryLEFURLs
    self.inputDEFURL = inputDEFURL
    self.outputDirectoryURL = outputDirectoryURL
    self.runIdentifier = runIdentifier
    self.environment = environment
    self.requiresSemanticCompleteness = requiresSemanticCompleteness
  }

  private static func isSafePathComponent(_ value: String) -> Bool {
    !value.isEmpty
      && value.trimmingCharacters(in: .whitespacesAndNewlines) == value
      && value != "."
      && value != ".."
      && !value.contains("/")
      && !value.contains("\\")
      && !value.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains)
  }
}
