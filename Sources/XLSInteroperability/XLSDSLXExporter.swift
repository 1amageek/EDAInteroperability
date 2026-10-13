import CircuiteFoundation
import CircuiteFoundationCrypto
import CircuiteFoundationFoundation
import Foundation
import LogicIR
import LogicDesignSerialization

public struct XLSDSLXExporter: Sendable {
  public init() {}

  public func export(
    _ snapshot: LogicDesignSnapshot,
    inputRevision: DesignRevisionReference? = nil
  ) throws(XLSInteroperabilityError) -> XLSDSLXExport {
    let canonicalDigest: ContentDigest
    do {
      canonicalDigest = try ContentDigest(
        algorithm: .sha256,
        hexadecimalValue: LogicDesignSnapshotCodec.digest(snapshot)
      )
    } catch {
      throw .invalidDesign(error.localizedDescription)
    }

    let matchingModules = snapshot.rtl.modules.filter { $0.name == snapshot.rtl.topModuleName }
    guard matchingModules.count == 1, let module = matchingModules.first else {
      throw .invalidDesign("The top module must resolve to exactly one RTL module.")
    }

    var losses = try structuralLosses(module)
    var mappedCount = UInt64(module.ports.count)
    let inputPorts = module.ports.filter { $0.direction == .input }
    let outputPorts = module.ports.filter { $0.direction == .output }
    let knownTypes = try typeMap(module: module, losses: &losses)
    let assignmentByTarget = try assignmentMap(module: module, losses: &losses)
    let orderedAssignments = try orderedAssignments(
      assignmentByTarget,
      module: module,
      losses: &losses
    )

    var statements: [String] = []
    for assignment in orderedAssignments {
      guard case .identifier(let target) = assignment.target else {
        continue
      }
      guard let type = knownTypes[target] else {
        losses.append(try loss(
          code: "xls-unknown-assignment-target",
          message: "Assignment target \(target) has no supported canonical type.",
          path: "module/\(module.name)/assignment/\(assignment.id)"
        ))
        continue
      }
      do {
        let expression = try render(
          assignment.value,
          expectedType: type,
          knownTypes: knownTypes
        )
        guard expression.type == type else {
          throw XLSInteroperabilityError.invalidDesign(
            "Assignment target \(target) has type \(type.dslxName), but its expression has type \(expression.type.dslxName)."
          )
        }
        statements.append("  let \(target): \(type.dslxName) = \(expression.source);")
        mappedCount += 1
      } catch let error {
        losses.append(try loss(
          code: "xls-unsupported-expression",
          message: error.localizedDescription,
          path: "module/\(module.name)/assignment/\(assignment.id)"
        ))
      }
    }

    for output in outputPorts where assignmentByTarget[output.name] == nil {
      losses.append(try loss(
        code: "xls-output-unassigned",
        message: "Output \(output.name) has no continuous assignment.",
        path: "module/\(module.name)/port/\(output.name)"
      ))
    }

    let preliminaryReport = InteroperabilityReport(
      sourceSystem: .lsi,
      targetSystem: .googleXLS,
      direction: .exportFromLSI,
      sourceDigest: canonicalDigest,
      mappedObjectCount: mappedCount,
      unmappedSemanticCount: UInt64(losses.filter { $0.severity == .error }.count),
      losses: losses
    )
    guard preliminaryReport.isSemanticallyComplete else {
      throw .semanticLoss(preliminaryReport)
    }

    var parameterValues: [String] = []
    for port in inputPorts {
      guard let type = knownTypes[port.name] else {
        throw XLSInteroperabilityError.invalidDesign("Input port type was not resolved.")
      }
      parameterValues.append("\(port.name): \(type.dslxName)")
    }
    let parameters = parameterValues.joined(separator: ", ")
    let returnType: String
    let returnValue: String
    if outputPorts.count == 1, let output = outputPorts.first, let type = knownTypes[output.name] {
      returnType = type.dslxName
      returnValue = output.name
    } else {
      var types: [String] = []
      for port in outputPorts {
        guard let type = knownTypes[port.name] else {
          throw XLSInteroperabilityError.invalidDesign("Output port type was not resolved.")
        }
        types.append(type.dslxName)
      }
      returnType = "(" + types.joined(separator: ", ") + ")"
      returnValue = "(" + outputPorts.map(\.name).joined(separator: ", ") + ")"
    }
    let source = ([
      "pub fn \(module.name)(\(parameters)) -> \(returnType) {",
    ] + statements + [
      "  \(returnValue)",
      "}",
      "",
    ]).joined(separator: "\n")

    let sourceDigest: ContentDigest
    do {
      sourceDigest = try SHA256ContentDigester().digest(data: Data(source.utf8), using: .sha256)
    } catch {
      throw .digestFailure(error.localizedDescription)
    }
    let report = InteroperabilityReport(
      sourceSystem: .lsi,
      targetSystem: .googleXLS,
      direction: .exportFromLSI,
      sourceDigest: canonicalDigest,
      targetDigest: sourceDigest,
      mappedObjectCount: mappedCount,
      unmappedSemanticCount: 0,
      losses: losses
    )
    return XLSDSLXExport(
      inputRevision: inputRevision,
      source: source,
      sourceDigest: sourceDigest,
      report: report
    )
  }

  private func structuralLosses(
    _ module: RTLModule
  ) throws(XLSInteroperabilityError) -> [InteroperabilityLoss] {
    var losses: [InteroperabilityLoss] = []
    if module.ports.allSatisfy({ $0.direction != .output }) {
      do {
        losses.append(try loss(
          code: "xls-output-missing",
          message: "The DSLX hardware function must expose at least one output.",
          path: "module/\(module.name)/ports"
        ))
      } catch let error {
        throw error
      }
    }
    let unsupported: [(String, Int)] = [
      ("parameter", module.parameters.count),
      ("memory", module.memories.count),
      ("process", module.processes.count),
      ("instance", module.instances.count),
      ("generate-block", module.generateBlocks.count),
    ]
    for (kind, count) in unsupported where count > 0 {
      do {
        losses.append(try loss(
          code: "xls-unsupported-\(kind)",
          message: "The DSLX function adapter does not map RTL \(kind) constructs.",
          path: "module/\(module.name)/\(kind)"
        ))
      } catch let error {
        throw .invalidDesign(error.localizedDescription)
      }
    }
    return losses
  }

  private func typeMap(
    module: RTLModule,
    losses: inout [InteroperabilityLoss]
  ) throws(XLSInteroperabilityError) -> [String: DSLXType] {
    var result: [String: DSLXType] = [:]
    for port in module.ports {
      guard isIdentifier(port.name), port.direction == .input || port.direction == .output,
        port.rangeExpression == nil, supports(port.dataType)
      else {
        do {
          losses.append(try loss(
            code: "xls-unsupported-port",
            message: "Port \(port.name) cannot be represented by the DSLX function adapter.",
            path: "module/\(module.name)/port/\(port.name)"
          ))
        } catch let error {
          throw .invalidDesign(error.localizedDescription)
        }
        continue
      }
      result[port.name] = DSLXType(width: port.range?.width ?? 1, signed: port.isSigned)
    }
    for signal in module.signals {
      guard isIdentifier(signal.name), signal.rangeExpression == nil, supports(signal.dataType) else {
        do {
          losses.append(try loss(
            code: "xls-unsupported-signal",
            message: "Signal \(signal.name) cannot be represented by the DSLX function adapter.",
            path: "module/\(module.name)/signal/\(signal.name)"
          ))
        } catch let error {
          throw .invalidDesign(error.localizedDescription)
        }
        continue
      }
      result[signal.name] = DSLXType(width: signal.range?.width ?? 1, signed: signal.isSigned)
    }
    return result
  }

  private func assignmentMap(
    module: RTLModule,
    losses: inout [InteroperabilityLoss]
  ) throws(XLSInteroperabilityError) -> [String: RTLAssignment] {
    var result: [String: RTLAssignment] = [:]
    for assignment in module.assignments {
      guard !assignment.nonBlocking, case .identifier(let target) = assignment.target,
        isIdentifier(target), result[target] == nil
      else {
        do {
          losses.append(try loss(
            code: "xls-unsupported-assignment-target",
            message: "Assignment \(assignment.id) is not a unique continuous identifier assignment.",
            path: "module/\(module.name)/assignment/\(assignment.id)"
          ))
        } catch let error {
          throw .invalidDesign(error.localizedDescription)
        }
        continue
      }
      result[target] = assignment
    }
    return result
  }

  private func orderedAssignments(
    _ assignmentsByTarget: [String: RTLAssignment],
    module: RTLModule,
    losses: inout [InteroperabilityLoss]
  ) throws(XLSInteroperabilityError) -> [RTLAssignment] {
    let inputNames = Set(module.ports.lazy.filter { $0.direction == .input }.map(\.name))
    var remaining = assignmentsByTarget
    for inputName in inputNames where remaining[inputName] != nil {
      let assignment = remaining.removeValue(forKey: inputName)
      losses.append(try loss(
        code: "xls-input-assignment",
        message: "Input port \(inputName) cannot also be a DSLX local assignment target.",
        path: "module/\(module.name)/assignment/\(assignment?.id ?? inputName)"
      ))
    }
    var available = inputNames
    var ordered: [RTLAssignment] = []
    while !remaining.isEmpty {
      let readyTargets = remaining.keys.filter { target in
        guard let assignment = remaining[target] else { return false }
        let internalDependencies = referencedIdentifiers(in: assignment.value)
          .intersection(assignmentsByTarget.keys)
        return internalDependencies.isSubset(of: available)
      }.sorted()
      guard !readyTargets.isEmpty else {
        for target in remaining.keys.sorted() {
          guard let assignment = remaining[target] else { continue }
          losses.append(try loss(
            code: "xls-cyclic-assignment",
            message: "Assignment target \(target) participates in a cyclic or unresolved dependency.",
            path: "module/\(module.name)/assignment/\(assignment.id)"
          ))
        }
        break
      }
      for target in readyTargets {
        guard let assignment = remaining.removeValue(forKey: target) else { continue }
        ordered.append(assignment)
        available.insert(target)
      }
    }
    return ordered
  }

  private func referencedIdentifiers(in expression: RTLExpression) -> Set<String> {
    switch expression {
    case .identifier(let name): return [name]
    case .unary(_, let operand): return referencedIdentifiers(in: operand)
    case .binary(_, let left, let right):
      return referencedIdentifiers(in: left).union(referencedIdentifiers(in: right))
    case .ternary(let condition, let ifTrue, let ifFalse):
      return referencedIdentifiers(in: condition)
        .union(referencedIdentifiers(in: ifTrue))
        .union(referencedIdentifiers(in: ifFalse))
    case .concatenate(let values):
      return values.reduce(into: Set<String>()) { result, value in
        result.formUnion(referencedIdentifiers(in: value))
      }
    case .index(let value, let index):
      return referencedIdentifiers(in: value).union(referencedIdentifiers(in: index))
    case .partSelect(let value, let msb, let lsb):
      return referencedIdentifiers(in: value)
        .union(referencedIdentifiers(in: msb))
        .union(referencedIdentifiers(in: lsb))
    case .integer, .string: return []
    }
  }

  private func render(
    _ expression: RTLExpression,
    expectedType: DSLXType?,
    knownTypes: [String: DSLXType]
  ) throws(XLSInteroperabilityError) -> RenderedExpression {
    switch expression {
    case .identifier(let name):
      guard isIdentifier(name) else { throw .invalidDesign("Identifier \(name) is not valid DSLX.") }
      guard let type = knownTypes[name] else {
        throw .invalidDesign("Identifier \(name) has no canonical type in the exported module.")
      }
      return RenderedExpression(source: name, type: type)
    case .integer(let value, let width, let valueSigned):
      guard let resolvedWidth = width ?? expectedType?.width else {
        throw .invalidDesign("An integer without an explicit width has no contextual DSLX type.")
      }
      guard resolvedWidth > 0 else { throw .invalidDesign("Integer width must be positive.") }
      let type = DSLXType(
        width: resolvedWidth,
        signed: valueSigned || (width == nil && expectedType?.signed == true)
      )
      return RenderedExpression(source: "\(type.dslxName):\(value)", type: type)
    case .unary(let operation, let operand):
      guard ["!", "-"].contains(operation) else {
        throw .invalidDesign("Unary operator \(operation) is not supported by the DSLX adapter.")
      }
      let rendered = try render(
        operand,
        expectedType: expectedType,
        knownTypes: knownTypes
      )
      return RenderedExpression(source: "(\(operation)\(rendered.source))", type: rendered.type)
    case .binary(let operation, let left, let right):
      guard ["+", "-", "*", "/", "%", "&", "|", "^", "<<", ">>", "==", "!=", "<", "<=", ">", ">="].contains(operation) else {
        throw .invalidDesign("Binary operator \(operation) is not supported by the DSLX adapter.")
      }
      let comparison = ["==", "!=", "<", "<=", ">", ">="].contains(operation)
      let operandExpectation = comparison ? nil : expectedType
      let renderedLeft = try render(
        left,
        expectedType: operandExpectation,
        knownTypes: knownTypes
      )
      let renderedRight = try render(
        right,
        expectedType: renderedLeft.type,
        knownTypes: knownTypes
      )
      guard renderedLeft.type == renderedRight.type else {
        throw .invalidDesign(
          "Binary operator \(operation) requires matching operand types, found \(renderedLeft.type.dslxName) and \(renderedRight.type.dslxName)."
        )
      }
      return RenderedExpression(
        source: "(\(renderedLeft.source) \(operation) \(renderedRight.source))",
        type: comparison ? DSLXType(width: 1, signed: false) : renderedLeft.type
      )
    case .ternary(let condition, let ifTrue, let ifFalse):
      let conditionValue = try render(
        condition,
        expectedType: DSLXType(width: 1, signed: false),
        knownTypes: knownTypes
      )
      guard conditionValue.type == DSLXType(width: 1, signed: false) else {
        throw .invalidDesign("A DSLX conditional requires an unsigned one-bit condition.")
      }
      let trueValue = try render(
        ifTrue,
        expectedType: expectedType,
        knownTypes: knownTypes
      )
      let falseValue = try render(
        ifFalse,
        expectedType: trueValue.type,
        knownTypes: knownTypes
      )
      guard trueValue.type == falseValue.type else {
        throw .invalidDesign("DSLX conditional branches must have the same type.")
      }
      return RenderedExpression(
        source: "if \(conditionValue.source) == u1:1 { \(trueValue.source) } else { \(falseValue.source) }",
        type: trueValue.type
      )
    case .string, .concatenate, .index, .partSelect:
      throw .invalidDesign("The expression uses a construct outside the supported DSLX subset.")
    }
  }

  private func supports(_ type: LogicDataType) -> Bool {
    type == .logic || type == .wire || type == .reg
  }

  private func isIdentifier(_ value: String) -> Bool {
    guard let first = value.utf8.first,
      (first == 95 || (first >= 65 && first <= 90) || (first >= 97 && first <= 122))
    else {
      return false
    }
    return value.utf8.dropFirst().allSatisfy {
      $0 == 95 || ($0 >= 48 && $0 <= 57) || ($0 >= 65 && $0 <= 90) || ($0 >= 97 && $0 <= 122)
    }
  }

  private func loss(
    code: String,
    message: String,
    path: String
  ) throws(XLSInteroperabilityError) -> InteroperabilityLoss {
    do {
      return try InteroperabilityLoss(
        systemID: .googleXLS,
        severity: .error,
        kind: .unsupportedConstruct,
        code: code,
        message: message,
        sourcePath: path
      )
    } catch {
      throw .invalidDesign(error.localizedDescription)
    }
  }

  private struct DSLXType: Sendable, Equatable {
    let width: Int
    let signed: Bool

    var dslxName: String { "\(signed ? "s" : "u")\(width)" }
  }

  private struct RenderedExpression: Sendable {
    let source: String
    let type: DSLXType
  }
}
