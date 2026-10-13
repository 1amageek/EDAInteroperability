import CircuiteFoundation
import CircuiteFoundationCrypto
import CircuiteFoundationFoundation
import Foundation
import LogicIR
import LogicDesignSerialization

public struct XLSIRImporter: XLSIRImporting {
  private let validator: any LogicDataflowValidating
  private let digester: any ContentDigesting

  public init(
    validator: any LogicDataflowValidating = LogicDataflowValidator(),
    digester: any ContentDigesting = SHA256ContentDigester()
  ) {
    self.validator = validator
    self.digester = digester
  }

  public func importIR(
    _ data: Data,
    inputRevision: DesignRevisionReference? = nil
  ) throws(XLSInteroperabilityError) -> XLSIRImport {
    guard let source = String(data: data, encoding: .utf8) else {
      throw .invalidSource("The source is not valid UTF-8.")
    }

    let sourceDigest: ContentDigest
    do {
      sourceDigest = try digester.digest(data: data, using: .sha256)
    } catch {
      throw .digestFailure(error.localizedDescription)
    }

    let parsed: XLSIRParseResult
    do {
      var parser = try XLSIRParser(source: source)
      parsed = try parser.parse()
    } catch {
      throw .invalidSource(error.localizedDescription)
    }

    var losses: [InteroperabilityLoss] = []
    do {
      for parserLoss in parsed.losses {
        losses.append(try InteroperabilityLoss(
          systemID: .googleXLS,
          severity: .error,
          kind: .unsupportedConstruct,
          code: parserLoss.code,
          message: parserLoss.message,
          sourcePath: parserLoss.sourcePath
        ))
      }
      let validation = validator.validate(parsed.design)
      for diagnostic in validation.diagnostics where diagnostic.severity == .error {
        let normalizedCode = diagnostic.code
          .lowercased()
          .replacingOccurrences(of: "_", with: "-")
        losses.append(try InteroperabilityLoss(
          systemID: .googleXLS,
          severity: .error,
          kind: .unmappedObject,
          code: "xls-ir-\(normalizedCode)",
          message: diagnostic.message,
          sourcePath: diagnostic.entity
        ))
      }
    } catch {
      throw .invalidDesign(error.localizedDescription)
    }

    let canonicalData: Data
    do {
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.sortedKeys]
      canonicalData = try encoder.encode(parsed.design)
    } catch {
      throw .invalidDesign("The canonical dataflow design could not be encoded: \(error.localizedDescription)")
    }
    let canonicalDigest: ContentDigest
    do {
      canonicalDigest = try digester.digest(data: canonicalData, using: .sha256)
    } catch {
      throw .digestFailure(error.localizedDescription)
    }

    let report = InteroperabilityReport(
      sourceSystem: .googleXLS,
      targetSystem: .lsi,
      direction: .importToLSI,
      sourceDigest: sourceDigest,
      targetDigest: canonicalDigest,
      mappedObjectCount: mappedObjectCount(in: parsed.design),
      unmappedSemanticCount: UInt64(losses.count),
      losses: losses
    )
    guard report.isSemanticallyComplete else {
      throw .semanticLoss(report)
    }
    return XLSIRImport(
      inputRevision: inputRevision,
      design: parsed.design,
      sourceDigest: sourceDigest,
      canonicalDigest: canonicalDigest,
      report: report
    )
  }

  private func mappedObjectCount(in design: LogicDataflowDesign) -> UInt64 {
    let functionObjectCount = design.functions.reduce(0) {
      $0 + 1 + $1.parameters.count + $1.nodes.count
    }
    let processObjectCount = design.processes.reduce(0) {
      $0 + 1 + $1.stateElements.count + $1.nodes.count
    }
    return UInt64(1 + design.channels.count + functionObjectCount + processObjectCount)
  }
}
