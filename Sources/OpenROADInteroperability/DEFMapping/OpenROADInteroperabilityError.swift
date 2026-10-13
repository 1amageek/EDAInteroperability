import CircuiteFoundation
import Foundation

public enum OpenROADInteroperabilityError: Error, Sendable, Hashable, LocalizedError {
  case invalidSnapshot(String)
  case semanticLoss(InteroperabilityReport)
  case digestFailure(String)

  public var errorDescription: String? {
    switch self {
    case .invalidSnapshot(let reason):
      return "Physical design interchange failed: \(reason)"
    case .semanticLoss:
      return "DEF interchange would lose canonical physical-design semantics."
    case .digestFailure(let reason):
      return "Physical interchange digest failed: \(reason)"
    }
  }
}
