import CircuiteFoundation
import Foundation

public protocol XLSIRImporting: Sendable {
  func importIR(
    _ data: Data,
    inputRevision: DesignRevisionReference?
  ) throws(XLSInteroperabilityError) -> XLSIRImport
}
