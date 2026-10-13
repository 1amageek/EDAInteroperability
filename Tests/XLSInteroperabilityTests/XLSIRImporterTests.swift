import Foundation
import LogicIR
import LogicDesignSerialization
import Testing
import XLSInteroperability

@Suite("XLS IR import")
struct XLSIRImporterTests {
  @Test("combinational functions import into canonical dataflow IR")
  func importsFunction() throws {
    let source = """
    package arithmetic

    top fn add_one(input: bits[32] id=10) -> bits[32] {
      one.1: bits[32] = literal(value=1, id=1)
      ret sum.2: bits[32] = add(input, one.1, id=2)
    }
    """

    let result = try XLSIRImporter().importIR(Data(source.utf8))

    #expect(result.design.packageName == "arithmetic")
    #expect(result.design.topEntityName == "add_one")
    #expect(result.design.functions.first?.parameters.first?.externalNumericID == 10)
    #expect(result.design.functions.first?.nodes.count == 2)
    #expect(result.report.isSemanticallyComplete)
    #expect(result.report.sourceDigest == result.sourceDigest)
    #expect(result.report.targetDigest == result.canonicalDigest)
  }

  @Test("process state reads and next values retain state semantics")
  func importsStatefulProcess() throws {
    let source = """
    package stateful

    top proc counter(count: bits[32], init={0}) {
      count: bits[32] = state_read(state_element=count, id=1)
      one.2: bits[32] = literal(value=1, id=2)
      sum.3: bits[32] = add(count, one.2, id=3)
      update.4: () = next_value(state_element=count, value=sum.3, id=4)
    }
    """

    let result = try XLSIRImporter().importIR(Data(source.utf8))
    let process = try #require(result.design.processes.first)

    #expect(process.stateElements.count == 1)
    #expect(process.nodes.map(\.operation.kind) == [
      .stateRead,
      .literal,
      .add,
      .nextValue,
    ])
    #expect(process.nextStateValues.isEmpty)
  }

  @Test("channel flow control and send receive operations remain canonical")
  func importsChannelProcess() throws {
    let source = """
    package streaming

    chan data(bits[32], id=0, kind=streaming, flow_control=ready_valid, ops=send_receive)

    top proc relay(init={}) {
      token.1: token = after_all(id=1)
      payload.2: bits[32] = literal(value=7, id=2)
      sent.3: token = send(token.1, payload.2, channel_id=0, id=3)
      received.4: (token, bits[32]) = receive(sent.3, channel_id=0, blocking=true, id=4)
    }
    """

    let result = try XLSIRImporter().importIR(Data(source.utf8))
    let channel = try #require(result.design.channels.first)
    let process = try #require(result.design.processes.first)

    #expect(channel.flowControl == .readyValid)
    #expect(channel.operations == .sendReceive)
    #expect(process.nodes.map(\.operation.kind) == [
      .afterAll,
      .literal,
      .send,
      .receive,
    ])
  }

  @Test("unsupported operations fail with a structured semantic loss")
  func unsupportedOperationFailsClosed() {
    let source = """
    package unsupported

    top fn partial_multiply(input: bits[32]) -> (bits[32], bits[32]) {
      ret product.1: (bits[32], bits[32]) = umulp(input, input, id=1)
    }
    """

    do {
      _ = try XLSIRImporter().importIR(Data(source.utf8))
      Issue.record("Unsupported operations must not import as complete canonical semantics.")
    } catch XLSInteroperabilityError.semanticLoss(let report) {
      #expect(!report.isSemanticallyComplete)
      #expect(report.losses.contains { $0.code == "xls-ir-unsupported-operation" })
    } catch {
      Issue.record("Unexpected error: \(error)")
    }
  }

  @Test("external opcodes map to neutral canonical operation kinds")
  func importsExtendedBitOperations() throws {
    let source = """
    package bit_operations

    top fn transform(input: bits[8], mask: bits[8], amount: bits[3]) -> bits[1] {
      combined.1: bits[8] = nand(input, mask, input, id=1)
      shifted.2: bits[8] = shll(combined.1, amount, id=2)
      reversed.3: bits[8] = reverse(shifted.2, id=3)
      ret compared.4: bits[1] = ult(reversed.3, input, id=4)
    }
    """

    let result = try XLSIRImporter().importIR(Data(source.utf8))
    let function = try #require(result.design.functions.first)

    #expect(function.nodes.map(\.operation.kind) == [
      .bitwiseNand,
      .shiftLeftLogical,
      .reverseBits,
      .unsignedLessThan,
    ])
    #expect(result.report.isSemanticallyComplete)
  }

  @Test("unresolved operands fail canonical validation")
  func unresolvedOperandFailsClosed() {
    let source = """
    package invalid

    top fn add_missing(input: bits[32]) -> bits[32] {
      ret sum.1: bits[32] = add(input, missing, id=1)
    }
    """

    do {
      _ = try XLSIRImporter().importIR(Data(source.utf8))
      Issue.record("Unresolved operands must not import successfully.")
    } catch XLSInteroperabilityError.semanticLoss(let report) {
      #expect(report.losses.contains {
        $0.code == "xls-ir-dataflow-operand-unresolved"
      })
    } catch {
      Issue.record("Unexpected error: \(error)")
    }
  }

  @Test("malformed source returns a typed source failure")
  func malformedSourceFails() {
    let source = "package broken top fn missing_body(input: bits[8]) -> bits[8]"

    #expect(throws: XLSInteroperabilityError.self) {
      _ = try XLSIRImporter().importIR(Data(source.utf8))
    }
  }

  @Test("signed textual literals preserve their fixed-width bit pattern")
  func importsNegativeLiteral() throws {
    let source = """
    package signed_literal

    top fn minimum() -> bits[8] {
      ret minimum.1: bits[8] = literal(value=-128, id=1)
    }
    """

    let result = try XLSIRImporter().importIR(Data(source.utf8))
    let function = try #require(result.design.functions.first)
    let node = try #require(function.nodes.first)
    let attribute = try #require(node.operation.attributes.first)
    guard case .literal(.bits(let value)) = attribute.value else {
      Issue.record("Expected a canonical fixed-width literal.")
      return
    }

    #expect(value.bytes == [0x80])
  }

  @Test("legacy proc state and named channel references normalize without losing transport policy")
  func importsOfficialProcAndChannelShape() throws {
    let source = """
    package channel_proc

    chan input_data(bits[32], id=0, kind=streaming, flow_control=none,
      ops=receive_only, fifo_depth=42, bypass=false, input_flop_kind=skid)
    chan output_data(bits[32], id=1, kind=streaming, flow_control=none,
      ops=send_only, strictness=arbitrary_static_order)
    top proc relay(my_token: token, my_state: bits[32], init={token, 42}) {
      received.1: (token, bits[32]) = receive(my_token, channel=input_data)
      token_value.2: token = tuple_index(received.1, index=0, id=2)
      data_value.3: bits[32] = tuple_index(received.1, index=1, id=3)
      sum.4: bits[32] = add(my_state, data_value.3, id=4)
      sent.5: token = send(token_value.2, sum.4, channel=output_data)
      next (sent.5, sum.4)
    }
    """

    let result = try XLSIRImporter().importIR(Data(source.utf8))
    let inputChannel = try #require(result.design.channels.first)
    let outputChannel = try #require(result.design.channels.last)
    let process = try #require(result.design.processes.first)

    #expect(inputChannel.fifoConfiguration?.depth == 42)
    #expect(inputChannel.fifoConfiguration?.bypass == false)
    #expect(inputChannel.fifoConfiguration?.inputFlopKind == .skid)
    #expect(outputChannel.strictness == .arbitraryStaticOrder)
    #expect(process.nodes.prefix(2).allSatisfy { $0.operation.kind == .stateRead })
    #expect(process.nextStateValues == ["sent.5", "sum.4"])
  }

  @Test("complex attributes on unsupported operations remain structured losses")
  func complexUnsupportedOperationFailsClosed() {
    let source = """
    package selection

    top fn choose(selector: bits[1], left: bits[32], right: bits[32]) -> bits[32] {
      ret selected.1: bits[32] = sel(selector, cases=[left, right], id=1)
    }
    """

    do {
      _ = try XLSIRImporter().importIR(Data(source.utf8))
      Issue.record("Unsupported select semantics must not import successfully.")
    } catch XLSInteroperabilityError.semanticLoss(let report) {
      #expect(report.losses.contains { $0.code == "xls-ir-unsupported-operation" })
      #expect(report.losses.contains {
        $0.code == "xls-ir-unsupported-operation-attribute"
      })
    } catch {
      Issue.record("Unexpected error: \(error)")
    }
  }

  @Test("valid unsupported blocks and source maps remain semantic losses")
  func unsupportedBlockFailsClosed() {
    let source = """
    package physical
    file_number 0 "physical.ir"

    top block pipeline(input: bits[32], output: bits[32]) {
      input: bits[32] = input_port(name=input, id=1)
      output: () = output_port(input, name=output, id=2)
    }
    """

    do {
      _ = try XLSIRImporter().importIR(Data(source.utf8))
      Issue.record("Unsupported block semantics must not import successfully.")
    } catch XLSInteroperabilityError.semanticLoss(let report) {
      #expect(report.losses.contains { $0.code == "xls-ir-unsupported-source-map" })
      #expect(report.losses.contains { $0.code == "xls-ir-unsupported-block" })
    } catch {
      Issue.record("Unexpected error: \(error)")
    }
  }
}
