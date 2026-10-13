import LogicIR
import LogicDesignSerialization
import Testing
import XLSInteroperability

@Suite
struct XLSDSLXExporterTests {
  @Test
  func exportsCombinationalFunctionToDSLX() throws {
    let snapshot = makeSnapshot()
    let result = try XLSDSLXExporter().export(snapshot)

    #expect(result.report.isSemanticallyComplete)
    #expect(result.source.contains("pub fn add(a: u8, b: u8) -> u8"))
    #expect(result.source.contains("let y: u8 = (a + b);"))
    #expect(result.source.hasSuffix("  y\n}\n"))
  }

  @Test
  func sequentialProcessFailsWithStructuredLoss() {
    var snapshot = makeSnapshot()
    snapshot.rtl.modules[0].processes = [
      RTLProcess(id: "p0", kind: .sequential)
    ]

    #expect(throws: XLSInteroperabilityError.self) {
      _ = try XLSDSLXExporter().export(snapshot)
    }
  }

  @Test
  func undefinedIdentifierFailsClosed() {
    var snapshot = makeSnapshot()
    snapshot.rtl.modules[0].assignments[0].value = .identifier("missing")

    #expect(throws: XLSInteroperabilityError.self) {
      _ = try XLSDSLXExporter().export(snapshot)
    }
  }

  @Test
  func cyclicContinuousAssignmentsFailClosed() {
    var snapshot = makeSnapshot()
    let range = LogicRange(msb: 7, lsb: 0)
    snapshot.rtl.modules[0].signals = [
      RTLSignal(id: "x", name: "x", range: range),
      RTLSignal(id: "z", name: "z", range: range),
    ]
    snapshot.rtl.modules[0].assignments = [
      RTLAssignment(id: "assign-x", target: .identifier("x"), value: .identifier("z")),
      RTLAssignment(id: "assign-z", target: .identifier("z"), value: .identifier("x")),
      RTLAssignment(id: "assign-y", target: .identifier("y"), value: .identifier("x")),
    ]

    #expect(throws: XLSInteroperabilityError.self) {
      _ = try XLSDSLXExporter().export(snapshot)
    }
  }

  private func makeSnapshot() -> LogicDesignSnapshot {
    let range = LogicRange(msb: 7, lsb: 0)
    let module = RTLModule(
      id: "module-add",
      name: "add",
      ports: [
        RTLPort(id: "a", name: "a", direction: .input, range: range),
        RTLPort(id: "b", name: "b", direction: .input, range: range),
        RTLPort(id: "y", name: "y", direction: .output, range: range),
      ],
      assignments: [
        RTLAssignment(
          id: "assign-y",
          target: .identifier("y"),
          value: .binary(operator: "+", left: .identifier("a"), right: .identifier("b"))
        )
      ]
    )
    return LogicDesignSnapshot(
      rtl: RTLDesign(topModuleName: "add", modules: [module])
    )
  }
}
