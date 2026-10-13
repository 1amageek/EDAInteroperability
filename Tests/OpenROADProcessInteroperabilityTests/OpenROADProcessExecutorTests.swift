import CircuiteFoundation
import Foundation
import OpenROADProcessInteroperability
import SignoffToolSupport
import Testing

@Suite
struct OpenROADProcessExecutorTests {
  @Test
  func completedNonzeroRetainsRawResultWhenLogsFail() async throws {
    let root = try makeFixtureDirectory()
    defer { do { try FileManager.default.removeItem(at: root) } catch { Issue.record("Cleanup: \(error)") } }
    let fixture = try makeFixture(in: root)
    let executor: any OpenROADProcessExecuting = OpenROADProcessExecutor(processRunner: RetentionFailureRunner())
    do {
      _ = try await executor.execute(makeRequest(fixture: fixture, runIdentifier: "result-retention"), control: nil)
      Issue.record("Retention failure must refuse with the known result retained")
    } catch let error as OpenROADProcessInteroperabilityError {
      guard case .resultRetentionFailed(_, let result, _, let stderrPath, _) = error else { throw error }
      #expect(result.exitCode == 7)
      #expect(result.standardOutputData == Data([255]))
      #expect(result.standardErrorData == Data([254]))
      #expect(try Data(contentsOf: URL(fileURLWithPath: stderrPath)) == result.standardErrorData)
    }
  }

  @Test
  func rejectsNativeExecutionPlanAtTheExternalBoundary() throws {
    let plan = try InteroperabilityExecutionPlan(backend: .native, purpose: .primary)

    #expect(throws: OpenROADProcessInteroperabilityError.self) {
      _ = try OpenROADProcessRequest(
        maximumOutputDEFByteCount: UInt64(Self.validDEF.utf8.count),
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
      guard case .semanticLoss(let report) = error else {
        Issue.record("Unexpected error: \(error)")
        try FileManager.default.removeItem(at: root)
        return
      }
      #expect(!report.isSemanticallyComplete)
      #expect(report.unmappedSemanticCount > 0)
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
      let control = TimedProcessControl()
      control.requestCancellation()
      _ = try await executor.execute(request, control: control)
      Issue.record("Cancellation must prevent external execution.")
    } catch let error as OpenROADProcessInteroperabilityError {
      guard case .ownedProcessFailure(
        let phase,
        _,
        let stdoutPath,
        let stderrPath,
        _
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

  @Test
  func concurrentLeafAdmissionHasExactlyOneOwner() async throws {
    let root = try makeFixtureDirectory()
    defer { do { try FileManager.default.removeItem(at: root) } catch { Issue.record("Fixture cleanup failed: \(error)") } }
    let fixture = try makeFixture(in: root)
    let request = try makeRequest(fixture: fixture, runIdentifier: "shared-leaf")
    let executor: any OpenROADProcessExecuting = OpenROADProcessExecutor(processRunner: FakeOpenROADProcessRunner())
    let admissions = try await withThrowingTaskGroup(of: Bool.self, returning: [Bool].self) { group in
      for _ in 0..<2 {
        group.addTask {
          do { _ = try await executor.execute(request, control: nil); return true }
          catch OpenROADProcessInteroperabilityError.outputScopeAlreadyExists { return false }
        }
      }
      var admissions: [Bool] = []
      for try await admission in group { admissions.append(admission) }
      return admissions
    }
    #expect(admissions.filter { $0 }.count == 1)
    #expect(admissions.filter { !$0 }.count == 1)
  }

  @Test
  func processFailurePreservesRawBytesWhenLogRetentionFails() async throws {
    let root = try makeFixtureDirectory()
    defer { do { try FileManager.default.removeItem(at: root) } catch { Issue.record("Fixture cleanup failed: \(error)") } }
    let fixture = try makeFixture(in: root)
    let request = try makeRequest(fixture: fixture, runIdentifier: "raw-failure")
    let executor = OpenROADProcessExecutor(processRunner: RawFailureRunner())
    do { _ = try await executor.execute(request); Issue.record("Failure must remain a failure") }
    catch let error as OpenROADProcessInteroperabilityError {
      guard case .ownedProcessFailure(let phase, let failure, _, _, let retention) = error else {
        Issue.record("Wrong failure: \(error)"); return
      }
      #expect(phase == "version probe")
      #expect(failure.cause == .cancelled)
      #expect(failure.standardOutputData == Data([255]))
      #expect(failure.standardErrorData == Data([254]))
      #expect(retention?.contains("stdout retention failed") == true)
    }
  }

  @Test
  func realControlledPOSIXProcessRetainsRawSuccessAndTimeoutEvidence() async throws {
    let root = try makeFixtureDirectory()
    defer { do { try FileManager.default.removeItem(at: root) } catch { Issue.record("Fixture cleanup failed: \(error)") } }
    let fixture = try makeFixture(in: root)
    let script = root.appendingPathComponent("controlled-process.py")
    let text = #"""
#!/usr/bin/python3
import os, pathlib, re, sys, time
if sys.argv[1:] == ['-version']:
    print('OpenROAD controlled POSIX fixture')
    sys.exit(0)
sys.stdout.buffer.write(bytes([255])); sys.stdout.flush()
sys.stderr.buffer.write(bytes([254])); sys.stderr.flush()
if os.environ.get('EDA_PROCESS_TEST_MODE') == 'timeout':
    time.sleep(30)
else:
    driver = pathlib.Path(sys.argv[-1]).read_text()
    source = re.search(r'read_def \{([^}]*)\}', driver).group(1)
    target = re.search(r'write_def \{([^}]*)\}', driver).group(1)
    pathlib.Path(target).write_bytes(pathlib.Path(source).read_bytes())
"""#
    try Data(text.utf8).write(to: script)
    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)
    func command(_ mode: String, identifier: String) throws -> OpenROADProcessRequest {
      var environment = ProcessInfo.processInfo.environment
      environment["EDA_PROCESS_TEST_MODE"] = mode
      return try OpenROADProcessRequest(maximumOutputDEFByteCount: UInt64(Self.validDEF.utf8.count),
        executionPlan: InteroperabilityExecutionPlan(backend: .external(.openROAD), purpose: .compatibility),
        executableURL: script, technologyLEFURL: fixture.technologyLEFURL,
        libraryLEFURLs: [fixture.libraryLEFURL], inputDEFURL: fixture.inputDEFURL,
        outputDirectoryURL: fixture.outputDirectoryURL, runIdentifier: identifier, environment: environment)
    }
    let runner: any TimedProcessRunning = TimedProcessRunner(timeoutSeconds: 2,
      maximumOutputByteCount: 64, cleanupTimeoutSeconds: 2)
    let executor: any OpenROADProcessExecuting = OpenROADProcessExecutor(processRunner: runner)
    let result = try await executor.execute(command("success", identifier: "controlled-success"), control: nil)
    #expect(try Data(contentsOf: result.runDirectoryURL.appendingPathComponent("openroad.stdout.log")) == Data([255]))
    #expect(try Data(contentsOf: result.runDirectoryURL.appendingPathComponent("openroad.stderr.log")) == Data([254]))
    do {
      _ = try await executor.execute(command("timeout", identifier: "controlled-timeout"), control: nil)
      Issue.record("Controlled child must time out")
    } catch let error as OpenROADProcessInteroperabilityError {
      guard case .ownedProcessFailure(let phase, let failure, let stdout, let stderr, let retention) = error else {
        Issue.record("Wrong failure: \(error)"); return
      }
      #expect(phase == "execution")
      #expect(failure.cause == .timedOut(timeoutSeconds: 2))
      #expect(failure.standardOutputData == Data([255]))
      #expect(failure.standardErrorData == Data([254]))
      #expect(retention == nil)
      #expect(try Data(contentsOf: URL(fileURLWithPath: stdout)) == failure.standardOutputData)
      #expect(try Data(contentsOf: URL(fileURLWithPath: stderr)) == failure.standardErrorData)
      if let cleanup = failure.cleanupHandle { try await cleanup.close(timeoutSeconds: 2) }
    }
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
        maximumOutputDEFByteCount: UInt64(Self.validDEF.utf8.count),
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
    control: TimedProcessControl?
  ) async throws -> TimedProcessResult {
    if control?.request != nil {
      throw TimedProcessError.executionFailed(TimedProcessFailure(
        executablePath: process.executableURL?.path ?? "<unknown>", cause: .cancelled,
        standardOutputData: Data(), standardErrorData: Data()))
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

private struct RawFailureRunner: TimedProcessRunning {
  func run(process: Process, control: TimedProcessControl?) async throws -> TimedProcessResult {
    guard let directory = process.currentDirectoryURL else { throw FakeRunnerError.missingCommand("cwd") }
    try FileManager.default.createDirectory(at: directory.appendingPathComponent("version.stdout.log"), withIntermediateDirectories: false)
    throw TimedProcessError.executionFailed(TimedProcessFailure(
      executablePath: process.executableURL?.path ?? "missing", cause: .cancelled,
      standardOutputData: Data([255]), standardErrorData: Data([254])))
  }
}

private struct RetentionFailureRunner: TimedProcessRunning {
  func run(process: Process, control: TimedProcessControl?) async throws -> TimedProcessResult {
    let cwd = try #require(process.currentDirectoryURL)
    try FileManager.default.createDirectory(at: cwd.appendingPathComponent("version.stdout.log"), withIntermediateDirectories: false)
    return TimedProcessResult(exitCode: 7, standardOutputData: Data([255]), standardErrorData: Data([254]))
  }
}
