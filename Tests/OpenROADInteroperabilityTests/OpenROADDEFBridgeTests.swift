import OpenROADInteroperability
import PhysicalDesignCore
import Testing

@Suite
struct OpenROADDEFBridgeTests {
  @Test
  func losslessSubsetRoundTripsThroughDEF() throws {
    let snapshot = PhysicalDesignSnapshot(
      topCell: "top",
      die: .init(x: 0, y: 0, width: 100_000, height: 100_000),
      cells: [
        .init(id: "U1", master: "NAND2", x: 1_000, y: 2_000, width: 1000, height: 2000, placed: true)
      ]
    )
    let bridge = OpenROADDEFBridge()
    let exported = try bridge.export(snapshot)
    let imported = try bridge.importDEF(exported.data)

    #expect(exported.report.isSemanticallyComplete)
    #expect(imported.report.isSemanticallyComplete)
    #expect(imported.snapshot.topCell == "top")
    #expect(imported.snapshot.cells.map(\.id) == ["U1"])
  }

  @Test
  func missingGeometryCannotBecomeLossySuccess() {
    do {
      _ = try OpenROADDEFBridge().export(.init(topCell: "top"), requiresSemanticCompleteness: false)
      Issue.record("Missing die must fail before DEF bytes are produced.")
    } catch .invalidSnapshot(let message) { #expect(!message.isEmpty) }
    catch { Issue.record("Expected invalidSnapshot, received \(error)") }
  }

  @Test
  func canonicalStateOutsideDEFSubsetFailsClosed() {
    let snapshot = PhysicalDesignSnapshot(
      topCell: "top",
      die: .init(x: 0, y: 0, width: 100, height: 100),
      core: .init(x: 10, y: 10, width: 80, height: 80)
    )

    #expect(throws: OpenROADInteroperabilityError.self) {
      _ = try OpenROADDEFBridge().export(snapshot)
    }
  }
}
