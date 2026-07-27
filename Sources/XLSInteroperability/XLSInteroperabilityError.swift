import CircuiteFoundation
import Foundation

public enum XLSInteroperabilityError: Error, Sendable, Hashable, LocalizedError {
  case invalidSource(String)
  case invalidDesign(String)
  case semanticLoss(InteroperabilityReport)
  case digestFailure(String)

  public var errorDescription: String? {
    switch self {
    case .invalidSource(let reason):
      return "The XLS IR source is invalid: \(reason)"
    case .invalidDesign(let reason):
      return "The canonical logic design cannot be exchanged with XLS: \(reason)"
    case .semanticLoss:
      return "The XLS interchange contains semantics outside the supported canonical subset."
    case .digestFailure(let reason):
      return "The XLS interchange digest could not be produced: \(reason)"
    }
  }
}
