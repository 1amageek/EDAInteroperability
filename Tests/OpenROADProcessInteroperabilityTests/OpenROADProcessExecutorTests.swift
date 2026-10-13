import CircuiteFoundation
import Foundation
import OpenROADProcessInteroperability
import SignoffToolSupport
import Testing

@Suite
struct OpenROADProcessExecutorTests {
  @Test
  func rejectsNativeExecutionPlanAtTheExternalBoundary() throws {
    let plan = try InteroperabilityExecutionPlan(backend: .native, purpose: .primary)

    #expect(throws: OpenROADProcessInteroperabilityError.self) {
      _ = try OpenROADProcessRequest(
        executionPlan: plan,
        executableURL: URL(fileURLWithPath: "/usr/bin/true"),
        technologyLEFURL: URL(fileURLWithPath: "/tmp/technology.lef"),
        libraryLEFURLs: [URL(fileURLWithPath: "/tmp/library.lef")],
        inputDEFURL: URL(fileURLWithPath: "/tmp/input.def"),
        outputDirectoryURL: URL(fileURLWithPath: "/tmp/runs"),
        runIdentifier: "invalid-plan"
      )
    }
  }

  @Test
  func executesQualifiedDEFRoundTripAndRetainsEvidence() async throws {
    let root = try makeFixtureDirectory()
    let fixture = try makeFixture(in: root)
    let request = try makeRequest(fixture: fixture, runIdentifier: "success")
    let executor = OpenROADProcessExecutor(processRunner: FakeOpenROADProcessRunner())

    let result = try await executor.execute(request)

    #expect(result.tool.identifier == "openroad")
    #expect(result.tool.version == "OpenROAD 2.0-test")
    #expect(result.importedDesign.snapshot.topCell == "top")
    #expect(result.importedDesign.report.isSemanticallyComplete)
    #expect(result.inputArtifacts.count == 5)
    #expect(result.outputArtifacts.count == 5)
    #expect(result.provenance.producer == result.tool)
    #expect(result.provenance.environment?.environmentDigest != nil)
    #expect(result.provenance.invocation?.arguments.prefix(2) == ["-no_init", "-exit"])

    let driverURL = result.runDirectoryURL.appendingPathComponent("openroad-driver.tcl")
    let driver = try String(contentsOf: driverURL, encoding: .utf8)
    #expect(driver.contains("set exit_on_error 1"))
    #expect(driver.contains("set file_continue_on_error 0"))
    #expect(driver.contains("read_lef -tech"))
    #expect(driver.contains("read_lef -library"))
    #expect(driver.contains("read_def"))
    #expect(driver.contains("write_def"))

    try FileManager.default.removeItem(at: root)
  }

  @Test
  func nonzeroExecutionRetainsLogsAndFailsExplicitly() async throws {
    let root = try makeFixtureDirectory()
    let fixture = try makeFixture(in: root)
    let request = try makeRequest(fixture: fixture, runIdentifier: "failure")
    let executor = OpenROADProcessExecutor(
      processRunner: FakeOpenROADProcessRunner(executionExitCode: 9)
    )

    do {
      _ = try await executor.execute(request)
      Issue.record("A nonzero OpenROAD exit must fail.")
    } catch let error as OpenROADProcessInteroperabilityError {
      guard case .executionFailed(let exitCode, let stdoutPath, let stderrPath) = error else {
        Issue.record("Unexpected error: \(error)")
        try FileManager.default.removeItem(at: root)
        return
      }
      #expect(exitCode == 9)
      #expect(FileManager.default.fileExists(atPath: stdoutPath))
      #expect(FileManager.default.fileExists(atPath: stderrPath))
    }

    try FileManager.default.removeItem(at: root)
  }

  @Test
  func semanticallyInvalidOutputFailsAfterSuccessfulProcessExit() async throws {
    let root = try makeFixtureDirectory()
    let fixture = try makeFixture(in: root)
    let request = try makeRequest(fixture: fixture, runIdentifier: "invalid-output")
    let executor = OpenROADProcessExecutor(
      processRunner: FakeOpenROADProcessRunner(outputMode: .invalidDEF)
    )

    do {
      _ = try await executor.execute(request)
      Issue.record("An invalid output DEF must not be published as success.")
    } catch let error as OpenROADProcessInteroperabilityError {
      guard case .interoperabilityFailure = error else {
        Issue.record("Unexpected error: \(error)")
        try FileManager.default.removeItem(at: root)
        return
      }
    }

    try FileManager.default.removeItem(at: root)
  }

  @Test
  func existingRunScopeIsNeverOverwritten() async throws {
    let root = try makeFixtureDirectory()
    let fixture = try makeFixture(in: root)
    let request = try makeRequest(fixture: fixture, runIdentifier: "immutable-run")
    let executor = OpenROADProcessExecutor(processRunner: FakeOpenROADProcessRunner())
    _ = try await executor.execute(request)

    do {
      _ = try await executor.execute(request)
      Issue.record("An existing run scope must not be overwritten.")
    } catch let error as OpenROADProcessInteroperabilityError {
      guard case .outputScopeAlreadyExists = error else {
        Issue.record("Unexpected error: \(error)")
        try FileManager.default.removeItem(at: root)
        return
      }
    }

    try FileManager.default.removeItem(at: root)
  }

  @Test
  func cancellationIsForwardedAndCapturedAsProcessEvidence() async throws {
    let root = try makeFixtureDirectory()
    let fixture = try makeFixture(in: root)
    let request = try makeRequest(fixture: fixture, runIdentifier: "cancelled")
    let executor = OpenROADProcessExecutor(processRunner: FakeOpenROADProcessRunner())

    do {
      _ = try await executor.execute(request) { true }
      Issue.record("Cancellation must prevent external execution.")
    } catch let error as OpenROADProcessInteroperabilityError {
      guard case .processRunnerFailure(
        let phase,
        _,
        let stdoutPath,
        let stderrPath
      ) = error else {
        Issue.record("Unexpected error: \(error)")
        try FileManager.default.removeItem(at: root)
        return
      }
      #expect(phase == "version probe")
      #expect(FileManager.default.fileExists(atPath: stdoutPath))
      #expect(FileManager.default.fileExists(atPath: stderrPath))
    }

    try FileManager.default.removeItem(at: root)
  }

  private func makeFixtureDirectory() throws -> URL {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("openroad-process-tests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    return root
  }

  private func makeFixture(in root: URL) throws -> Fixture {
    let technologyLEFURL = root.appendingPathComponent("technology.lef")
    let libraryLEFURL = root.appendingPathComponent("library.lef")
    let inputDEFURL = root.appendingPathComponent("input.def")
    let outputDirectoryURL = root.appendingPathComponent("runs", isDirectory: true)
    try Data("VERSION 5.8 ;\nEND LIBRARY\n".utf8).write(to: technologyLEFURL)
    try Data("VERSION 5.8 ;\nEND LIBRARY\n".utf8).write(to: libraryLEFURL)
    try Data(Self.validDEF.utf8).write(to: inputDEFURL)
    return Fixture(
      executableURL: URL(fileURLWithPath: "/usr/bin/true"),
      technologyLEFURL: technologyLEFURL,
      libraryLEFURL: libraryLEFURL,
      inputDEFURL: inputDEFURL,
      outputDirectoryURL: outputDirectoryURL
    )
  }

  private func makeRequest(
    fixture: Fixture,
    runIdentifier: String
  ) throws -> OpenROADProcessRequest {
    let plan = try InteroperabilityExecutionPlan(
      backend: .external(.openROAD),
      purpose: .compatibility
    )
    return try OpenROADProcessRequest(
      executionPlan: plan,
      executableURL: fixture.executableURL,
      technologyLEFURL: fixture.technologyLEFURL,
      libraryLEFURLs: [fixture.libraryLEFURL],
      inputDEFURL: fixture.inputDEFURL,
      outputDirectoryURL: fixture.outputDirectoryURL,
      runIdentifier: runIdentifier,
      environment: ["LC_ALL": "C"]
    )
  }

  private static let validDEF = """
    VERSION 5.8 ;
    DIVIDERCHAR "/" ;
    BUSBITCHARS "[]" ;
    DESIGN top ;
    UNITS DISTANCE MICRONS 1000 ;
    DIEAREA ( 0 0 ) ( 100000 100000 ) ;
    COMPONENTS 1 ;
    - U1 NAND2 + PLACED ( 1000 2000 ) N + PROPERTY XCI_CELL_WIDTH 1000 XCI_CELL_HEIGHT 2000 ;
    END COMPONENTS
    END DESIGN
    """
}

private struct Fixture: Sendable {
  let executableURL: URL
  let technologyLEFURL: URL
  let libraryLEFURL: URL
  let inputDEFURL: URL
  let outputDirectoryURL: URL
}

private struct FakeOpenROADProcessRunner: TimedProcessRunning {
  enum OutputMode: Sendable {
    case copyInput
    case invalidDEF
  }

  let executionExitCode: Int32
  let outputMode: OutputMode

  init(
    executionExitCode: Int32 = 0,
    outputMode: OutputMode = .copyInput
  ) {
    self.executionExitCode = executionExitCode
    self.outputMode = outputMode
  }

  func run(
    process: Process,
    cancellationCheck: (@Sendable () async throws -> Bool)?
  ) async throws -> TimedProcessResult {
    if let cancellationCheck, try await cancellationCheck() {
      throw TimedProcessError.cancelled(
        executablePath: process.executableURL?.path ?? "<unknown>",
        standardOutput: "",
        standardError: ""
      )
    }
    let arguments = process.arguments ?? []
    if arguments == ["-version"] {
      return TimedProcessResult(
        exitCode: 0,
        standardOutput: "OpenROAD 2.0-test\n",
        standardError: ""
      )
    }
    guard let driverPath = arguments.last else {
      return TimedProcessResult(exitCode: 2, standardOutput: "", standardError: "missing driver")
    }
    if executionExitCode == 0 {
      let driver = try String(contentsOfFile: driverPath, encoding: .utf8)
      let inputPath = try path(in: driver, command: "read_def")
      let outputPath = try path(in: driver, command: "write_def")
      switch outputMode {
      case .copyInput:
        let data = try Data(contentsOf: URL(fileURLWithPath: inputPath), options: [.mappedIfSafe])
        try data.write(to: URL(fileURLWithPath: outputPath), options: .atomic)
      case .invalidDEF:
        try Data("not a DEF file\n".utf8).write(
          to: URL(fileURLWithPath: outputPath),
          options: .atomic
        )
      }
    }
    return TimedProcessResult(
      exitCode: executionExitCode,
      standardOutput: "execution stdout\n",
      standardError: executionExitCode == 0 ? "" : "execution failed\n"
    )
  }

  private func path(in driver: String, command: String) throws -> String {
    guard let line = driver.split(whereSeparator: \.isNewline).first(where: {
      $0.hasPrefix("\(command) {")
    }),
    let openingBrace = line.firstIndex(of: "{"),
    let closingBrace = line.lastIndex(of: "}") else {
      throw FakeRunnerError.missingCommand(command)
    }
    return String(line[line.index(after: openingBrace)..<closingBrace])
  }
}

private enum FakeRunnerError: Error {
  case missingCommand(String)
}
