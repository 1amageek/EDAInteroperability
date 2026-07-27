import CircuiteFoundation
import DesignDatabaseCore
import Foundation

public enum OpenDBInteroperabilityError: Error, Sendable, Equatable, LocalizedError {
  case invalidMapping(String)
  case invalidDocument(String)
  case database(DesignDatabaseError)
  case semanticLoss(InteroperabilityReport)

  public var errorDescription: String? {
    switch self {
    case .invalidMapping(let reason):
      return "OpenDB mapping is invalid: \(reason)"
    case .invalidDocument(let reason):
      return "OpenDB interchange document is invalid: \(reason)"
    case .database(let error):
      return error.localizedDescription
    case .semanticLoss:
      return "OpenDB conversion contains unmapped canonical semantics."
    }
  }
}
