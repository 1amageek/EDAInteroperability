import CircuiteFoundation
import CircuiteFoundationCrypto
import Foundation
import PhysicalDesignCore

public struct OpenROADDEFBridge: Sendable {
  public init() {}

  public func export(
    _ snapshot: PhysicalDesignSnapshot,
    inputRevision: DesignRevisionReference? = nil,
    requiresSemanticCompleteness: Bool = true
  ) throws(OpenROADInteroperabilityError) -> OpenROADDEFExport {
    var losses: [InteroperabilityLoss] = []
    for diagnostic in snapshot.validationDiagnostics() {
      losses.append(try loss(
        severity: .error,
        kind: .unsupportedConstruct,
        code: "openroad-invalid-canonical-snapshot",
        message: diagnostic,
        path: "snapshot"
      ))
    }
    if snapshot.die == nil {
      losses.append(try loss(
        severity: .error,
        kind: .approximatedSemantics,
        code: "openroad-missing-die",
        message: "DEF export would synthesize a fallback die area.",
        path: "snapshot/die"
      ))
    }
    if snapshot.core != nil {
      losses.append(try loss(
        severity: .error,
        kind: .droppedProperty,
        code: "openroad-core-not-independent-in-def",
        message: "The canonical core rectangle is not independently represented by this DEF subset.",
        path: "snapshot/core"
      ))
    }
    let unsupportedCounts: [(String, Int)] = [
      ("clock-tree", snapshot.clockTrees.count),
      ("via", snapshot.vias.count),
      ("fill", snapshot.fills.count),
      ("hotspot", snapshot.hotspots.count),
      ("antenna-repair", snapshot.antennaRepairs.count),
    ]
    for (kind, count) in unsupportedCounts {
      for index in 0..<count {
      losses.append(try loss(
        severity: .error,
        kind: .droppedProperty,
        code: "openroad-unmapped-\(kind)",
        message: "The supported DEF exchange subset does not preserve \(kind) state.",
        path: "snapshot/\(kind)/\(index)"
      ))
      }
    }
    for key in snapshot.metadata.keys.sorted() {
      losses.append(try loss(severity: .error, kind: .droppedProperty,
        code: "openroad-unmapped-metadata", message: "DEF does not preserve canonical metadata.",
        path: "snapshot/metadata/\(key)"))
    }
    if let state = snapshot.implementationState {
      let unsupportedState: [(String, Int)] = [
        ("power-domains", state.powerDomains.count),
        ("placement-proof", state.placementProof == nil ? 0 : 1),
        ("clock-route-constraints", state.clockRouteConstraints.count),
        ("routing-evidence", state.routingEvidence == nil ? 0 : 1),
        ("repair-proofs", state.repairProofs.count),
      ]
      for (kind, count) in unsupportedState {
        for index in 0..<count {
        losses.append(try loss(
          severity: .error,
          kind: .droppedProperty,
          code: "openroad-unmapped-implementation-\(kind)",
          message: "DEF is an exchange artifact and does not preserve canonical \(kind) evidence.",
          path: "snapshot/implementation-state/\(kind)/\(index)"
        ))
        }
      }
    }

    let canonicalDigest: ContentDigest
    do {
      canonicalDigest = try SHA256ContentDigester().digest(
        data: PhysicalDesignJSONCodec().encode(snapshot),
        using: .sha256
      )
    } catch {
      throw .digestFailure(error.localizedDescription)
    }
    let data: Data
    do { data = Data(try PhysicalDesignDEFWriter().write(snapshot).utf8) }
    catch { throw .invalidSnapshot(String(describing: error)) }
    let defDigest: ContentDigest
    do {
      defDigest = try SHA256ContentDigester().digest(data: data, using: .sha256)
    } catch {
      throw .digestFailure(error.localizedDescription)
    }
    let report = InteroperabilityReport(
      sourceSystem: .lsi,
      targetSystem: .openROAD,
      direction: .exportFromLSI,
      sourceDigest: canonicalDigest,
      targetDigest: defDigest,
      mappedObjectCount: mappedObjectCount(snapshot),
      unmappedSemanticCount: UInt64(losses.filter { $0.severity == .error }.count),
      losses: losses
    )
    if requiresSemanticCompleteness, !report.isSemanticallyComplete {
      throw .semanticLoss(report)
    }
    return OpenROADDEFExport(
      inputRevision: inputRevision,
      data: data,
      digest: defDigest,
      report: report
    )
  }

  public func importDEF(
    _ data: Data,
    outputRevision: DesignRevisionReference? = nil,
    requiresSemanticCompleteness: Bool = true
  ) throws(OpenROADInteroperabilityError) -> OpenROADDEFImport {
    let sourceDigest: ContentDigest
    do {
      sourceDigest = try SHA256ContentDigester().digest(data: data, using: .sha256)
    } catch {
      throw .digestFailure(error.localizedDescription)
    }
    let parsed = PhysicalDesignDEFParser().parse(data)
    var losses: [InteroperabilityLoss] = []
    for diagnostic in parsed.diagnostics {
      let severity: InteroperabilityLossSeverity
      if diagnostic.severity == .error || diagnostic.code.contains("unsupported") {
        severity = .error
      } else if diagnostic.severity == .warning {
        severity = .warning
      } else {
        severity = .information
      }
      losses.append(try loss(
        severity: severity,
        kind: diagnostic.code.contains("unsupported")
          ? .unsupportedConstruct
          : .externalDiagnostic,
        code: "openroad-\(diagnostic.code)",
        message: diagnostic.message,
        path: "def/\(diagnostic.section)/line-\(diagnostic.line)"
      ))
    }
    guard let snapshot = parsed.snapshot else {
      let report = InteroperabilityReport(
        sourceSystem: .openROAD,
        targetSystem: .lsi,
        direction: .importToLSI,
        sourceDigest: sourceDigest,
        mappedObjectCount: 0,
        unmappedSemanticCount: UInt64(max(1, losses.count)),
        losses: losses
      )
      throw .semanticLoss(report)
    }
    let targetDigest: ContentDigest
    do {
      targetDigest = try SHA256ContentDigester().digest(
        data: PhysicalDesignJSONCodec().encode(snapshot),
        using: .sha256
      )
    } catch {
      throw .digestFailure(error.localizedDescription)
    }
    let report = InteroperabilityReport(
      sourceSystem: .openROAD,
      targetSystem: .lsi,
      direction: .importToLSI,
      sourceDigest: sourceDigest,
      targetDigest: targetDigest,
      mappedObjectCount: mappedObjectCount(snapshot),
      unmappedSemanticCount: UInt64(losses.filter { $0.severity == .error }.count),
      losses: losses
    )
    if requiresSemanticCompleteness, !report.isSemanticallyComplete {
      throw .semanticLoss(report)
    }
    return OpenROADDEFImport(
      outputRevision: outputRevision,
      snapshot: snapshot,
      report: report
    )
  }

  private func mappedObjectCount(_ snapshot: PhysicalDesignSnapshot) -> UInt64 {
    UInt64(
      snapshot.rows.count + snapshot.cells.count + snapshot.pins.count + snapshot.nets.count
        + snapshot.blockages.count + snapshot.powerStructures.count + snapshot.routes.count
    )
  }

  private func loss(
    severity: InteroperabilityLossSeverity,
    kind: InteroperabilityLossKind,
    code: String,
    message: String,
    path: String
  ) throws(OpenROADInteroperabilityError) -> InteroperabilityLoss {
    do {
      return try InteroperabilityLoss(
        systemID: .openROAD,
        severity: severity,
        kind: kind,
        code: code,
        message: message,
        sourcePath: path
      )
    } catch {
      throw .invalidSnapshot(error.localizedDescription)
    }
  }
}
