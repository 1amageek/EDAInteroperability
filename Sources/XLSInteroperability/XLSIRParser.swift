import Foundation
import LogicIR
import LogicDesignSerialization

struct XLSIRParseResult {
  let design: LogicDataflowDesign
  let losses: [XLSIRParserLoss]
}

struct XLSIRParserLoss {
  let code: String
  let message: String
  let sourcePath: String
}

struct XLSIRParser {
  private let source: String
  private let tokens: [XLSIRToken]
  private var index = 0
  private var losses: [XLSIRParserLoss] = []

  init(source: String) throws {
    self.source = source
    self.tokens = try XLSIRLexer.tokenize(source)
  }

  mutating func parse() throws -> XLSIRParseResult {
    try expect("package")
    let packageName = try consumeIdentifier(role: "package name")
    var topEntityName: String?
    var functions: [LogicDataflowFunction] = []
    var processes: [LogicDataflowProcess] = []
    var channels: [LogicDataflowChannel] = []

    while !isAtEnd {
      if check("file_number") {
        try skipSourceMapDeclaration()
        continue
      }
      let isTop = consume("top")
      if check("chan") {
        guard !isTop else {
          throw syntax("A channel cannot be declared as the top entity.")
        }
        channels.append(try parseChannel())
      } else if check("fn") {
        let function = try parseFunction()
        if isTop {
          try setTop(function.name, current: &topEntityName)
        }
        functions.append(function)
      } else if check("proc") {
        let process = try parseProcess()
        if isTop {
          try setTop(process.name, current: &topEntityName)
        }
        processes.append(process)
      } else if check("block") {
        let blockName = try skipUnsupportedBlock()
        if isTop {
          try setTop(blockName, current: &topEntityName)
        }
        losses.append(XLSIRParserLoss(
          code: "xls-ir-unsupported-block",
          message: "Block (blockName) has no canonical LogicDesign block semantics.",
          sourcePath: "block/\(blockName)"
        ))
      } else {
        throw syntax("Expected chan, fn, proc, or block declaration.")
      }
      _ = consume(";")
    }

    return XLSIRParseResult(
      design: LogicDataflowDesign(
        packageName: packageName,
        topEntityName: topEntityName,
        functions: functions,
        processes: processes,
        channels: channels
      ),
      losses: losses
    )
  }

  private mutating func skipSourceMapDeclaration() throws {
    let declarationLine = tokens[index].line
    try expect("file_number")
    while !isAtEnd && tokens[index].line == declarationLine {
      index += 1
    }
    losses.append(XLSIRParserLoss(
      code: "xls-ir-unsupported-source-map",
      message: "XLS file-number source mapping has no canonical LogicDesign representation.",
      sourcePath: "source-map/line-\(declarationLine)"
    ))
  }

  private mutating func skipUnsupportedBlock() throws -> String {
    try expect("block")
    let name = try consumeIdentifier(role: "block name")
    while !isAtEnd && !check("{") {
      index += 1
    }
    try expect("{")
    var braceDepth = 1
    while !isAtEnd && braceDepth > 0 {
      if consume("{") {
        braceDepth += 1
      } else if consume("}") {
        braceDepth -= 1
      } else {
        index += 1
      }
    }
    guard braceDepth == 0 else {
      throw syntax("Block \(name) does not have a closing brace.")
    }
    return name
  }

  private mutating func parseFunction() throws -> LogicDataflowFunction {
    try expect("fn")
    let name = try consumeIdentifier(role: "function name")
    try expect("(")
    let parameters = try parseParameters()
    try expect(")")
    try expect("->")
    let returnType = try parseType()
    try expect("{")
    var nodes: [LogicDataflowNode] = []
    var returnValue: String?
    while !consume("}") {
      let parsedNode = try parseNode(owner: name)
      nodes.append(parsedNode.node)
      if parsedNode.isReturn {
        guard returnValue == nil else {
          throw syntax("Function \(name) contains multiple return nodes.")
        }
        returnValue = parsedNode.node.name
      }
    }
    guard let returnValue else {
      throw syntax("Function \(name) does not contain a return node.")
    }
    return LogicDataflowFunction(
      name: name,
      parameters: parameters,
      returnType: returnType,
      nodes: nodes,
      returnValue: returnValue
    )
  }

  private mutating func parseProcess() throws -> LogicDataflowProcess {
    try expect("proc")
    let name = try consumeIdentifier(role: "process name")
    try expect("(")
    var stateParameters: [LogicDataflowParameter] = []
    var initialValues: [LogicDataflowValue]?
    if !check(")") {
      repeat {
        if consume("init") {
          try expect("=")
          try expect("{")
          var values: [LogicDataflowValue] = []
          if !check("}") {
            for parameter in stateParameters {
              values.append(try parseValue(expectedType: parameter.type))
              if values.count < stateParameters.count {
                try expect(",")
              }
            }
          }
          try expect("}")
          initialValues = values
        } else {
          let parameterName = try consumeIdentifier(role: "state element name")
          try expect(":")
          stateParameters.append(LogicDataflowParameter(
            name: parameterName,
            type: try parseType()
          ))
        }
      } while consume(",")
    }
    try expect(")")
    let resolvedInitialValues = initialValues ?? []
    guard resolvedInitialValues.count == stateParameters.count else {
      throw syntax("Process \(name) init values must match its state element count.")
    }
    let stateElements = zip(stateParameters, resolvedInitialValues).map {
      LogicDataflowStateElement(name: $0.name, type: $0.type, initialValue: $1)
    }

    try expect("{")
    var nodes: [LogicDataflowNode] = []
    var nextStateValues: [String] = []
    while !consume("}") {
      if consume("next") {
        guard nextStateValues.isEmpty else {
          throw syntax("Process \(name) contains multiple next-state tuples.")
        }
        try expect("(")
        if !check(")") {
          repeat {
            nextStateValues.append(try consumeIdentifier(role: "next-state value"))
          } while consume(",")
        }
        try expect(")")
      } else {
        nodes.append(try parseNode(owner: name).node)
      }
    }
    for stateElement in stateElements.reversed() {
      if let existing = nodes.first(where: { $0.name == stateElement.name }) {
        guard existing.operation.kind == .stateRead else {
          throw syntax(
            "Process state name \(stateElement.name) is shadowed by a non-state-read node."
          )
        }
      } else {
        nodes.insert(
          LogicDataflowNode(
            name: stateElement.name,
            type: stateElement.type,
            operation: LogicDataflowOperation(
              kind: .stateRead,
              attributes: [
                LogicDataflowAttribute(
                  name: "state_element",
                  value: .identifier(stateElement.name)
                ),
              ]
            )
          ),
          at: 0
        )
      }
    }
    return LogicDataflowProcess(
      name: name,
      stateElements: stateElements,
      nodes: nodes,
      nextStateValues: nextStateValues
    )
  }

  private mutating func parseChannel() throws -> LogicDataflowChannel {
    try expect("chan")
    let name = try consumeIdentifier(role: "channel name")
    try expect("(")
    let type = try parseType()
    var channelID: UInt64?
    var kind: LogicDataflowChannel.Kind?
    var operations: LogicDataflowChannel.Operations?
    var flowControl: LogicDataflowChannel.FlowControl?
    var initialValues: [LogicDataflowValue] = []
    var strictness: LogicDataflowChannelStrictness?
    var fifoDepth: Int?
    var fifoBypass: Bool?
    var fifoImplementationName: String?
    var inputFlopKind: LogicDataflowFlopKind?
    var outputFlopKind: LogicDataflowFlopKind?
    while consume(",") {
      let attributeName = try consumeIdentifier(role: "channel attribute")
      try expect("=")
      switch attributeName {
      case "id":
        channelID = try consumeUInt64(role: "channel id")
      case "kind":
        let rawValue = try consumeIdentifier(role: "channel kind")
        switch rawValue {
        case "streaming": kind = .streaming
        case "single_value": kind = .singleValue
        default: throw syntax("Unsupported channel kind \(rawValue).")
        }
      case "ops":
        let rawValue = try consumeIdentifier(role: "channel operations")
        switch rawValue {
        case "send_only": operations = .sendOnly
        case "receive_only": operations = .receiveOnly
        case "send_receive": operations = .sendReceive
        default: throw syntax("Unsupported channel operation contract \(rawValue).")
        }
      case "flow_control":
        let rawValue = try consumeIdentifier(role: "channel flow control")
        switch rawValue {
        case "none": flowControl = LogicDataflowChannel.FlowControl.none
        case "ready_valid": flowControl = .readyValid
        default: throw syntax("Unsupported channel flow-control contract \(rawValue).")
        }
      case "initial_values":
        try expect("{")
        if !check("}") {
          repeat {
            initialValues.append(try parseValue(expectedType: type))
          } while consume(",")
        }
        try expect("}")
      case "strictness":
        let rawValue = try consumeIdentifier(role: "channel strictness")
        switch rawValue {
        case "proven_mutually_exclusive": strictness = .provenMutuallyExclusive
        case "total_order": strictness = .totalOrder
        case "runtime_ordered": strictness = .runtimeOrdered
        case "arbitrary_static_order": strictness = .arbitraryStaticOrder
        default: throw syntax("Unsupported channel strictness \(rawValue).")
        }
      case "fifo_depth":
        fifoDepth = try consumePositiveInt(role: "FIFO depth")
      case "bypass":
        fifoBypass = try consumeBoolean(role: "FIFO bypass")
      case "fifo_wrapper":
        fifoImplementationName = try consumeIdentifier(role: "FIFO implementation")
      case "input_flop_kind":
        inputFlopKind = try parseFlopKind(role: "input flop kind")
      case "output_flop_kind":
        outputFlopKind = try parseFlopKind(role: "output flop kind")
      default:
        losses.append(XLSIRParserLoss(
          code: "xls-ir-unsupported-channel-attribute",
          message: "Channel attribute \(attributeName) has no canonical semantics.",
          sourcePath: "channel/\(name)/\(attributeName)"
        ))
        _ = try consumeOpaqueAttributeValue(role: attributeName)
      }
    }
    try expect(")")
    guard let channelID, let kind, let operations else {
      throw syntax("Channel \(name) requires id, kind, and ops attributes.")
    }
    let hasFIFOConfiguration = fifoDepth != nil
      || fifoBypass != nil
      || fifoImplementationName != nil
      || inputFlopKind != nil
      || outputFlopKind != nil
    return LogicDataflowChannel(
      id: channelID,
      name: name,
      type: type,
      kind: kind,
      operations: operations,
      flowControl: flowControl,
      initialValues: initialValues,
      strictness: strictness,
      fifoConfiguration: hasFIFOConfiguration
        ? LogicDataflowFIFOConfiguration(
          depth: fifoDepth,
          bypass: fifoBypass,
          implementationName: fifoImplementationName,
          inputFlopKind: inputFlopKind,
          outputFlopKind: outputFlopKind
        )
        : nil
    )
  }

  private mutating func parseParameters() throws -> [LogicDataflowParameter] {
    var parameters: [LogicDataflowParameter] = []
    if !check(")") {
      repeat {
        let name = try consumeIdentifier(role: "parameter name")
        try expect(":")
        let type = try parseType()
        let externalNumericID: UInt64?
        if consume("id") {
          try expect("=")
          externalNumericID = try consumeUInt64(role: "parameter id")
        } else {
          externalNumericID = nil
        }
        parameters.append(LogicDataflowParameter(
          name: name,
          type: type,
          externalNumericID: externalNumericID
        ))
      } while consume(",")
    }
    return parameters
  }

  private mutating func parseNode(owner: String) throws -> (node: LogicDataflowNode, isReturn: Bool) {
    let isReturn = consume("ret")
    let name = try consumeIdentifier(role: "node name")
    try expect(":")
    let type = try parseType()
    try expect("=")
    let operationName = try consumeIdentifier(role: "operation name")
    let operationKind = XLSOpcodeMapping.canonicalKind(for: operationName) ?? .unsupported
    if operationKind == .unsupported {
      losses.append(XLSIRParserLoss(
        code: "xls-ir-unsupported-operation",
        message: "Operation \(operationName) has no canonical LogicDesign semantics.",
        sourcePath: "\(owner)/\(name)"
      ))
    }
    try expect("(")
    var operands: [String] = []
    var attributes: [LogicDataflowAttribute] = []
    var externalNumericID: UInt64?
    if !check(")") {
      repeat {
        if hasFollowingEquals {
          let attributeName = try consumeIdentifier(role: "operation attribute")
          try expect("=")
          if attributeName == "id" {
            externalNumericID = try consumeUInt64(role: "node id")
          } else {
            let value = try parseOperationAttribute(
              named: attributeName,
              operation: operationKind,
              externalOperationName: operationName,
              resultType: type,
              owner: owner,
              nodeName: name
            )
            attributes.append(LogicDataflowAttribute(name: attributeName, value: value))
          }
        } else {
          operands.append(try consumeIdentifier(role: "operand"))
        }
      } while consume(",")
    }
    try expect(")")
    return (
      LogicDataflowNode(
        name: name,
        type: type,
        operation: LogicDataflowOperation(
          kind: operationKind,
          operands: operands,
          attributes: attributes
        ),
        externalNumericID: externalNumericID
      ),
      isReturn
    )
  }

  private mutating func parseOperationAttribute(
    named name: String,
    operation: LogicDataflowOperationKind,
    externalOperationName: String,
    resultType: LogicDataflowType,
    owner: String,
    nodeName: String
  ) throws -> LogicDataflowAttributeValue {
    let supportedAttributes: Set<String>
    if operation == .literal {
      supportedAttributes = ["value"]
    } else if operation == .tupleIndex {
      supportedAttributes = ["index"]
    } else if operation == .stateRead {
      supportedAttributes = ["state_element", "predicate"]
    } else if operation == .nextValue {
      supportedAttributes = ["state_element", "value", "predicate"]
    } else if operation == .send {
      supportedAttributes = ["channel", "channel_id"]
    } else if operation == .receive {
      supportedAttributes = ["channel", "channel_id", "blocking"]
    } else {
      supportedAttributes = []
    }
    if !supportedAttributes.contains(name) {
      losses.append(XLSIRParserLoss(
        code: "xls-ir-unsupported-operation-attribute",
        message: "Attribute \(name) on \(externalOperationName) has no canonical semantics.",
        sourcePath: "\(owner)/\(nodeName)/\(name)"
      ))
    }

    switch name {
    case "channel":
      return .identifier(try consumeIdentifier(role: "channel name"))
    case "channel_id":
      return .unsignedInteger(try consumeUInt64(role: "channel id"))
    case "index":
      return .integer(try consumeInt64(role: "tuple index"))
    case "blocking":
      let value = try consumeIdentifier(role: "blocking flag")
      guard value == "true" || value == "false" else {
        throw syntax("The blocking attribute must be true or false.")
      }
      return .boolean(value == "true")
    case "value" where operation == .literal:
      return .literal(try parseValue(expectedType: resultType))
    case "state_element", "value", "predicate":
      return .identifier(try consumeIdentifier(role: name))
    default:
      return .text(try consumeOpaqueAttributeValue(role: name))
    }
  }

  private mutating func parseType() throws -> LogicDataflowType {
    let primary: LogicDataflowType
    if consume("bits") {
      try expect("[")
      let width = try consumePositiveInt(role: "bit width")
      try expect("]")
      primary = .bits(width: width)
    } else if consume("token") {
      primary = .token
    } else if consume("(") {
      var elements: [LogicDataflowType] = []
      if !check(")") {
        repeat {
          elements.append(try parseType())
        } while consume(",")
      }
      try expect(")")
      primary = .tuple(elements)
    } else {
      throw syntax("Expected bits, token, or tuple type.")
    }

    var result = primary
    while consume("[") {
      let count = try consumePositiveInt(role: "array count")
      try expect("]")
      result = .array(element: result, count: count)
    }
    return result
  }

  private mutating func parseValue(expectedType: LogicDataflowType) throws -> LogicDataflowValue {
    if check("bits") {
      let explicitType = try parseType()
      guard explicitType == expectedType else {
        throw syntax("Typed literal does not match its expected type.")
      }
      try expect(":")
    }
    switch expectedType {
    case .bits(let width):
      let literal = try consumeScalar(role: "bit literal")
      do {
        return .bits(try LogicBitVector(width: width, literalText: literal))
      } catch {
        throw syntax("Invalid bits[\(width)] literal \(literal): \(error.localizedDescription)")
      }
    case .token:
      try expect("token")
      return .token
    case .tuple(let elementTypes):
      try expect("(")
      var values: [LogicDataflowValue] = []
      for elementType in elementTypes {
        values.append(try parseValue(expectedType: elementType))
        if values.count < elementTypes.count {
          try expect(",")
        }
      }
      try expect(")")
      return .tuple(values)
    case .array(let elementType, let count):
      let closing: String
      if consume("[") {
        closing = "]"
      } else {
        try expect("{")
        closing = "}"
      }
      var values: [LogicDataflowValue] = []
      for offset in 0..<count {
        values.append(try parseValue(expectedType: elementType))
        if offset + 1 < count {
          try expect(",")
        }
      }
      try expect(closing)
      return .array(values)
    }
  }

  private mutating func setTop(_ name: String, current: inout String?) throws {
    guard current == nil else {
      throw syntax("XLS IR may declare only one top entity.")
    }
    current = name
  }

  private var hasFollowingEquals: Bool {
    index + 1 < tokens.count && text(tokens[index + 1]) == "="
  }

  private var isAtEnd: Bool { index >= tokens.count }

  private func check(_ expected: String) -> Bool {
    guard !isAtEnd else { return false }
    return text(tokens[index]) == expected
  }

  @discardableResult
  private mutating func consume(_ expected: String) -> Bool {
    guard check(expected) else { return false }
    index += 1
    return true
  }

  private mutating func expect(_ expected: String) throws {
    guard consume(expected) else {
      throw syntax("Expected '\(expected)'.")
    }
  }

  private mutating func consumeIdentifier(role: String) throws -> String {
    let value = try consumeScalar(role: role)
    guard let first = value.first,
          first.isLetter || first == "_",
          value.allSatisfy({ $0.isLetter || $0.isNumber || "_.$".contains($0) }) else {
      throw syntax("Invalid \(role) '\(value)'.")
    }
    return value
  }

  private mutating func consumeScalar(role: String) throws -> String {
    guard !isAtEnd else {
      throw syntax("Expected \(role), but reached the end of the source.")
    }
    let value = String(text(tokens[index]))
    guard !XLSIRLexer.punctuation.contains(value) else {
      throw syntax("Expected \(role), found '\(value)'.")
    }
    index += 1
    return value
  }

  private mutating func consumeUInt64(role: String) throws -> UInt64 {
    let value = try consumeScalar(role: role)
    guard let parsed = UInt64(value) else {
      throw syntax("Invalid \(role) '\(value)'.")
    }
    return parsed
  }

  private mutating func consumeInt64(role: String) throws -> Int64 {
    let value = try consumeScalar(role: role)
    guard let parsed = Int64(value) else {
      throw syntax("Invalid \(role) '\(value)'.")
    }
    return parsed
  }

  private mutating func consumePositiveInt(role: String) throws -> Int {
    let value = try consumeScalar(role: role)
    guard let parsed = Int(value), parsed > 0 else {
      throw syntax("Invalid \(role) '\(value)'.")
    }
    return parsed
  }

  private mutating func consumeBoolean(role: String) throws -> Bool {
    let value = try consumeScalar(role: role)
    guard value == "true" || value == "false" else {
      throw syntax("Invalid \(role) '\(value)'.")
    }
    return value == "true"
  }

  private mutating func parseFlopKind(role: String) throws -> LogicDataflowFlopKind {
    let value = try consumeIdentifier(role: role)
    switch value {
    case "none": return .none
    case "flop": return .flop
    case "skid": return .skid
    case "zero_latency": return .zeroLatency
    default: throw syntax("Unsupported \(role) \(value).")
    }
  }

  private mutating func consumeOpaqueAttributeValue(role: String) throws -> String {
    guard !isAtEnd, !check(","), !check(")") else {
      throw syntax("Expected a value for \(role).")
    }
    let startIndex = index
    var parenthesesDepth = 0
    var bracketDepth = 0
    var braceDepth = 0
    while !isAtEnd {
      let value = String(text(tokens[index]))
      if parenthesesDepth == 0,
         bracketDepth == 0,
         braceDepth == 0,
         (value == "," || value == ")") {
        break
      }
      switch value {
      case "(": parenthesesDepth += 1
      case ")":
        guard parenthesesDepth > 0 else { break }
        parenthesesDepth -= 1
      case "[": bracketDepth += 1
      case "]": bracketDepth -= 1
      case "{": braceDepth += 1
      case "}": braceDepth -= 1
      default: break
      }
      guard parenthesesDepth >= 0, bracketDepth >= 0, braceDepth >= 0 else {
        throw syntax("Unbalanced delimiters in \(role).")
      }
      index += 1
    }
    guard parenthesesDepth == 0, bracketDepth == 0, braceDepth == 0,
          index > startIndex else {
      throw syntax("Unbalanced or empty value for \(role).")
    }
    let lowerBound = tokens[startIndex].range.lowerBound
    let upperBound = tokens[index - 1].range.upperBound
    return String(source[lowerBound..<upperBound])
  }

  private func text(_ token: XLSIRToken) -> Substring {
    source[token.range]
  }

  private func syntax(_ message: String) -> XLSIRSyntaxError {
    let line = index < tokens.count ? tokens[index].line : (tokens.last?.line ?? 1)
    return XLSIRSyntaxError(line: line, message: message)
  }
}

private struct XLSIRToken {
  let range: Range<String.Index>
  let line: Int
}

private enum XLSIRLexer {
  static let punctuation: Set<String> = [
    "(", ")", "[", "]", "{", "}", ",", ":", "=", ";", "->",
  ]

  static func tokenize(_ source: String) throws -> [XLSIRToken] {
    var tokens: [XLSIRToken] = []
    var index = source.startIndex
    var line = 1
    while index < source.endIndex {
      let character = source[index]
      if character == "\n" {
        line += 1
        index = source.index(after: index)
      } else if character.isWhitespace {
        index = source.index(after: index)
      } else if character == "/", nextCharacter(in: source, after: index) == "/" {
        while index < source.endIndex && source[index] != "\n" {
          index = source.index(after: index)
        }
      } else {
        let start = index
        if character == "-", nextCharacter(in: source, after: index) == ">" {
          index = source.index(index, offsetBy: 2)
        } else if "()[]{},:=;".contains(character) {
          index = source.index(after: index)
        } else {
          while index < source.endIndex {
            let current = source[index]
            if current.isWhitespace || "()[]{},:=;".contains(current) {
              break
            }
            if current == "/", nextCharacter(in: source, after: index) == "/" {
              break
            }
            if current == "-", nextCharacter(in: source, after: index) == ">" {
              break
            }
            index = source.index(after: index)
          }
          guard start != index else {
            throw XLSIRSyntaxError(line: line, message: "Unsupported source character.")
          }
        }
        tokens.append(XLSIRToken(range: start..<index, line: line))
      }
    }
    return tokens
  }

  private static func nextCharacter(in source: String, after index: String.Index) -> Character? {
    let next = source.index(after: index)
    guard next < source.endIndex else { return nil }
    return source[next]
  }
}

private struct XLSIRSyntaxError: Error, LocalizedError {
  let line: Int
  let message: String

  var errorDescription: String? {
    "Line \(line): \(message)"
  }
}
