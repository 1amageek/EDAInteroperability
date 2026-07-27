import CircuiteFoundation
import Foundation
import OpenROADInteroperability

public protocol OpenROADDEFImporting: Sendable {
  func importDEF(
    _ data: Data,
    outputRevision: DesignRevisionReference?,
    requiresSemanticCompleteness: Bool
  ) throws -> OpenROADDEFImport
}

extension OpenROADDEFBridge: OpenROADDEFImporting {}
