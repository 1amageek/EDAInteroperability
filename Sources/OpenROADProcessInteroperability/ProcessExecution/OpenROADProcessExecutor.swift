import CircuiteFoundation
import CircuiteFoundationCrypto
import CircuiteFoundationFileSystem
import CircuiteFoundationFoundation
import Foundation
import Darwin
import OpenROADInteroperability
import SignoffToolSupport

public struct OpenROADProcessExecutor: OpenROADProcessExecuting {
  private let processRunner: any TimedProcessRunning
  private let artifactReferencer: any ArtifactReferencing
  private let digester: any ContentDigesting
  private let bridge: any OpenROADDEFImporting

  public init(
    processRunner: any TimedProcessRunning,
    artifactReferencer: any ArtifactReferencing = LocalArtifactReferencer(),
    digester: any ContentDigesting = SHA256ContentDigester(),
    bridge: any OpenROADDEFImporting = OpenROADDEFBridge()
  ) {
    self.processRunner = processRunner
    self.artifactReferencer = artifactReferencer
    self.digester = digester
    self.bridge = bridge
  }

  public func execute(
    _ request: OpenROADProcessRequest,
    control: TimedProcessControl? = nil
  ) async throws -> OpenROADProcessResult {
    try validateInputs(request)
    let runDirectoryURL = request.outputDirectoryURL
      .appendingPathComponent(request.runIdentifier, isDirectory: true)
      .standardizedFileURL
    try createRunDirectory(runDirectoryURL)

    let initialReferences = try makeInputReferences(request: request)
    let executableDigest = initialReferences[0].digest

    let versionStdoutURL = runDirectoryURL.appendingPathComponent("version.stdout.log")
    let versionStderrURL = runDirectoryURL.appendingPathComponent("version.stderr.log")
    let versionResult = try await runProcess(
      executableURL: request.executableURL,
      arguments: ["-version"],
      environment: request.environment,
      workingDirectoryURL: runDirectoryURL,
      control: control,
      phase: "version probe",
      stdoutURL: versionStdoutURL,
      stderrURL: versionStderrURL
    )
    try retainResult(versionResult, phase: "version probe", stdoutURL: versionStdoutURL, stderrURL: versionStderrURL)
    guard versionResult.exitCode == 0 else {
      throw OpenROADProcessInteroperabilityError.versionProbeFailed(
        exitCode: versionResult.exitCode,
        stdoutPath: versionStdoutURL.path,
        stderrPath: versionStderrURL.path
      )
    }
    let observedVersion = try parseVersion(
      standardOutput: versionResult.standardOutput,
      standardError: versionResult.standardError
    )
    let tool = try makeToolIdentity(version: observedVersion)
    let adapter = try makeAdapterIdentity()
    try verifyExecutableDigest(
      request.executableURL,
      expected: executableDigest
    )

    let outputDEFURL = runDirectoryURL.appendingPathComponent("openroad-output.def")
    let driverURL = runDirectoryURL.appendingPathComponent("openroad-driver.tcl")
    let driver = try makeDriver(request: request, outputDEFURL: outputDEFURL)
    try write(driver, to: driverURL)
    let driverReference = try reference(
      driverURL,
      role: .input,
      kind: .request,
      format: .text
    )

    let startedAt = Date()
    let executionArguments = ["-no_init", "-exit", driverURL.path]
    let stdoutURL = runDirectoryURL.appendingPathComponent("openroad.stdout.log")
    let stderrURL = runDirectoryURL.appendingPathComponent("openroad.stderr.log")
    let processResult = try await runProcess(
      executableURL: request.executableURL,
      arguments: executionArguments,
      environment: request.environment,
      workingDirectoryURL: runDirectoryURL,
      control: control,
      phase: "execution",
      stdoutURL: stdoutURL,
      stderrURL: stderrURL
    )
    let completedAt = Date()
    try retainResult(processResult, phase: "execution", stdoutURL: stdoutURL, stderrURL: stderrURL)
    guard processResult.exitCode == 0 else {
      throw OpenROADProcessInteroperabilityError.executionFailed(
        exitCode: processResult.exitCode,
        stdoutPath: stdoutURL.path,
        stderrPath: stderrURL.path
      )
    }
    try validateOutputDEF(outputDEFURL, maximumByteCount: request.maximumOutputDEFByteCount)

    try verifyUnchangedInputs(
      request: request,
      initialReferences: initialReferences,
      executableDigest: executableDigest
    )

    let outputReferenceBeforeImport = try reference(
      outputDEFURL,
      role: .output,
      kind: .layout,
      format: .def
    )
    let outputData: Data
    do {
      // Materialization occurs once at the canonical parser boundary; retained artifacts stay file-backed.
      outputData = try readOutputDEF(outputDEFURL, maximumByteCount: request.maximumOutputDEFByteCount)
    } catch let error as OpenROADProcessInteroperabilityError {
      throw error
    } catch {
      throw OpenROADProcessInteroperabilityError.fileSystemFailure(
        path: outputDEFURL.path,
        reason: error.localizedDescription
      )
    }
    guard UInt64(outputData.count) == outputReferenceBeforeImport.byteCount,
          try digester.digest(data: outputData, using: .sha256) == outputReferenceBeforeImport.digest else {
      throw OpenROADProcessInteroperabilityError.outputChangedDuringImport(outputDEFURL.path)
    }
    let importedDesign: OpenROADDEFImport
    do {
      importedDesign = try bridge.importDEF(
        outputData,
        outputRevision: nil,
        requiresSemanticCompleteness: request.requiresSemanticCompleteness
      )
    } catch OpenROADInteroperabilityError.semanticLoss(let report) {
      throw OpenROADProcessInteroperabilityError.semanticLoss(report)
    } catch {
      throw OpenROADProcessInteroperabilityError.interoperabilityFailure(
        error.localizedDescription
      )
    }

    let finalDriverReference = try reference(
      driverURL,
      role: .input,
      kind: .request,
      format: .text
    )
    guard finalDriverReference.digest == driverReference.digest,
          finalDriverReference.byteCount == driverReference.byteCount else {
      throw OpenROADProcessInteroperabilityError.inputChangedDuringExecution(driverURL.path)
    }
    let outputReferenceAfterImport = try reference(
      outputDEFURL,
      role: .output,
      kind: .layout,
      format: .def
    )
    guard outputReferenceAfterImport.digest == outputReferenceBeforeImport.digest,
          outputReferenceAfterImport.byteCount == outputReferenceBeforeImport.byteCount else {
      throw OpenROADProcessInteroperabilityError.outputChangedDuringImport(outputDEFURL.path)
    }
    let stableInputs = try makeInputReferences(request: request)
      + [finalDriverReference]
    let outputArtifacts = try [
      reference(versionStdoutURL, role: .output, kind: .log, format: .text),
      reference(versionStderrURL, role: .output, kind: .log, format: .text),
      reference(stdoutURL, role: .output, kind: .log, format: .text),
      reference(stderrURL, role: .output, kind: .log, format: .text),
      outputReferenceAfterImport,
    ]
    let provenance = try makeProvenance(
      request: request,
      tool: tool,
      adapter: adapter,
      inputs: stableInputs,
      driverReference: driverReference,
      executionArguments: executionArguments,
      runDirectoryURL: runDirectoryURL,
      startedAt: startedAt,
      completedAt: completedAt
    )
    return OpenROADProcessResult(
      executionPlan: request.executionPlan,
      tool: tool,
      runDirectoryURL: runDirectoryURL,
      importedDesign: importedDesign,
      inputArtifacts: stableInputs,
      outputArtifacts: outputArtifacts,
      provenance: provenance
    )
  }

  private func validateInputs(_ request: OpenROADProcessRequest) throws {
    let urls = [request.executableURL, request.technologyLEFURL]
      + request.libraryLEFURLs
      + [request.inputDEFURL]
    try validateNonEmptyRegularFile(request.executableURL, label: "OpenROAD executable", executable: true)
    try validateNonEmptyRegularFile(request.technologyLEFURL, label: "technology LEF", executable: false)
    for libraryURL in request.libraryLEFURLs {
      try validateNonEmptyRegularFile(libraryURL, label: "library LEF", executable: false)
    }
    try validateNonEmptyRegularFile(request.inputDEFURL, label: "input DEF", executable: false)
    guard request.outputDirectoryURL.isFileURL,
          request.outputDirectoryURL.path.hasPrefix("/") else {
      throw OpenROADProcessInteroperabilityError.invalidInput(
        label: "output directory",
        path: request.outputDirectoryURL.absoluteString,
        reason: "An absolute file URL is required."
      )
    }
    for url in urls {
      try validateTclPath(url)
    }
    try validateTclPath(request.outputDirectoryURL)
  }

  private func validateNonEmptyRegularFile(
    _ url: URL,
    label: String,
    executable: Bool
  ) throws {
    guard url.isFileURL, url.path.hasPrefix("/") else {
      throw OpenROADProcessInteroperabilityError.invalidInput(
        label: label,
        path: url.absoluteString,
        reason: "An absolute file URL is required."
      )
    }
    let path = url.standardizedFileURL.path
    var isDirectory = ObjCBool(false)
    guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory),
          !isDirectory.boolValue else {
      throw OpenROADProcessInteroperabilityError.invalidInput(
        label: label,
        path: path,
        reason: "A regular file is required."
      )
    }
    let attributes: [FileAttributeKey: Any]
    do {
      attributes = try FileManager.default.attributesOfItem(atPath: path)
    } catch {
      throw OpenROADProcessInteroperabilityError.invalidInput(
        label: label,
        path: path,
        reason: error.localizedDescription
      )
    }
    guard attributes[.type] as? FileAttributeType == .typeRegular,
          let size = attributes[.size] as? NSNumber,
          size.int64Value > 0 else {
      throw OpenROADProcessInteroperabilityError.invalidInput(
        label: label,
        path: path,
        reason: "A non-empty regular file is required."
      )
    }
    if executable, !FileManager.default.isExecutableFile(atPath: path) {
      throw OpenROADProcessInteroperabilityError.invalidInput(
        label: label,
        path: path,
        reason: "The file is not executable."
      )
    }
  }

  private func validateOutputDEF(_ url: URL, maximumByteCount: UInt64) throws {
    var isDirectory = ObjCBool(false)
    guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
          !isDirectory.boolValue else {
      throw OpenROADProcessInteroperabilityError.outputMissing(url.path)
    }
    let attributes: [FileAttributeKey: Any]
    do {
      attributes = try FileManager.default.attributesOfItem(atPath: url.path)
    } catch {
      throw OpenROADProcessInteroperabilityError.fileSystemFailure(
        path: url.path,
        reason: error.localizedDescription
      )
    }
    guard attributes[.type] as? FileAttributeType == .typeRegular,
          let size = attributes[.size] as? NSNumber,
          size.int64Value > 0 else {
      throw OpenROADProcessInteroperabilityError.outputMissing(url.path)
    }
    guard size.uint64Value <= maximumByteCount else {
      throw OpenROADProcessInteroperabilityError.outputByteBudgetExceeded(
        limit: maximumByteCount, requested: size.uint64Value)
    }
  }

  private func readOutputDEF(_ url: URL, maximumByteCount: UInt64) throws -> Data {
    let file = try FileHandle(forReadingFrom: url)
    let bytes: Data
    do { bytes = try file.read(upToCount: Int(maximumByteCount) + 1) ?? Data() }
    catch {
      let primary = error
      do { try file.close() }
      catch {
        throw OpenROADProcessInteroperabilityError.fileSystemFailure(
          path: url.path, reason: "\(primary); close failed: \(error)")
      }
      throw primary
    }
    try file.close()
    guard UInt64(bytes.count) <= maximumByteCount else {
      throw OpenROADProcessInteroperabilityError.outputByteBudgetExceeded(
        limit: maximumByteCount, requested: UInt64(bytes.count))
    }
    return bytes
  }

  private func validateTclPath(_ url: URL) throws {
    let path = url.standardizedFileURL.path
    if path.contains("{") || path.contains("}")
      || path.unicodeScalars.contains(where: CharacterSet.newlines.contains) {
      throw OpenROADProcessInteroperabilityError.unsafeTclPath(path)
    }
  }

  private func createRunDirectory(_ runDirectoryURL: URL) throws {
    // The caller owns and keeps the parent directory stable; only leaf admission is atomic.
    do {
      try FileManager.default.createDirectory(
        at: runDirectoryURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    } catch {
      throw OpenROADProcessInteroperabilityError.fileSystemFailure(
        path: runDirectoryURL.path, reason: error.localizedDescription)
    }
    let result = runDirectoryURL.path.withCString { Darwin.mkdir($0, S_IRWXU) }
    guard result == 0 else {
      let reason = errno
      if reason == EEXIST {
        throw OpenROADProcessInteroperabilityError.outputScopeAlreadyExists(runDirectoryURL.path)
      }
      throw OpenROADProcessInteroperabilityError.fileSystemFailure(
        path: runDirectoryURL.path, reason: String(cString: strerror(reason)))
    }
  }

  private func runProcess(
    executableURL: URL,
    arguments: [String],
    environment: [String: String]?,
    workingDirectoryURL: URL,
    control: TimedProcessControl?,
    phase: String,
    stdoutURL: URL,
    stderrURL: URL
  ) async throws -> TimedProcessResult {
    let process = Process()
    process.executableURL = executableURL
    process.arguments = arguments
    process.environment = environment
    process.currentDirectoryURL = workingDirectoryURL
    do {
      return try await processRunner.run(
        process: process,
        control: control
      )
    } catch let error as TimedProcessError {
      if case .executionFailed(let failure) = error {
        let retentionFailure = retainFailureOutput(failure, stdoutURL: stdoutURL, stderrURL: stderrURL)
        throw OpenROADProcessInteroperabilityError.ownedProcessFailure(
          phase: phase, failure: failure, stdoutPath: stdoutURL.path,
          stderrPath: stderrURL.path, retentionFailure: retentionFailure)
      }
      throw OpenROADProcessInteroperabilityError.runnerRefused(phase: phase, cause: error)
    } catch {
      throw OpenROADProcessInteroperabilityError.processRunnerFailure(
        phase: phase, reason: error.localizedDescription,
        stdoutPath: stdoutURL.path, stderrPath: stderrURL.path)
    }
  }

  private func retainFailureOutput(_ failure: TimedProcessFailure,
    stdoutURL: URL, stderrURL: URL) -> String? {
    var failures: [String] = []
    do { try write(failure.standardOutputData, to: stdoutURL) }
    catch { failures.append("stdout retention failed: \(error)") }
    do { try write(failure.standardErrorData, to: stderrURL) }
    catch { failures.append("stderr retention failed: \(error)") }
    return failures.isEmpty ? nil : failures.joined(separator: "; ")
  }

  private func retainResult(_ result: TimedProcessResult, phase: String,
    stdoutURL: URL, stderrURL: URL) throws {
    var failures: [String] = []
    do { try write(result.standardOutputData, to: stdoutURL) }
    catch { failures.append("stdout: \(error)") }
    do { try write(result.standardErrorData, to: stderrURL) }
    catch { failures.append("stderr: \(error)") }
    if !failures.isEmpty {
      throw OpenROADProcessInteroperabilityError.resultRetentionFailed(phase: phase, result: result,
        stdoutPath: stdoutURL.path, stderrPath: stderrURL.path, reason: failures.joined(separator: "; "))
    }
  }

  private func parseVersion(standardOutput: String, standardError: String) throws -> String {
    let observation = [standardOutput, standardError].joined(separator: "\n")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard let line = observation.split(whereSeparator: \.isNewline).first else {
      throw OpenROADProcessInteroperabilityError.unexpectedToolIdentity(observation)
    }
    let version = String(line).trimmingCharacters(in: .whitespaces)
    // Official release builds emit v2.0-<revision-count>-g<commit> without a tool-name prefix.
    let releaseVersion = version.range(of: #"^v?[0-9]+\.[0-9]+(-[0-9]+-g[0-9a-f]+)?$"#,
      options: .regularExpression) != nil
    guard releaseVersion || version.hasPrefix("OpenROAD ") else {
      throw OpenROADProcessInteroperabilityError.unexpectedToolIdentity(observation)
    }
    return version
  }

  private func makeToolIdentity(version: String) throws -> ProducerIdentity {
    do {
      return try ProducerIdentity(kind: .tool, identifier: "openroad", version: version)
    } catch {
      throw OpenROADProcessInteroperabilityError.unexpectedToolIdentity(version)
    }
  }

  private func makeDriver(
    request: OpenROADProcessRequest,
    outputDEFURL: URL
  ) throws -> String {
    try validateTclPath(outputDEFURL)
    var lines = [
      "set exit_on_error 1",
      "set file_continue_on_error 0",
      "read_lef -tech {\(request.technologyLEFURL.standardizedFileURL.path)}",
    ]
    lines.append(contentsOf: request.libraryLEFURLs.map {
      "read_lef -library {\($0.standardizedFileURL.path)}"
    })
    lines.append("read_def {\(request.inputDEFURL.standardizedFileURL.path)}")
    lines.append("write_def {\(outputDEFURL.standardizedFileURL.path)}")
    return lines.joined(separator: "\n") + "\n"
  }

  private func write(_ value: String, to url: URL) throws {
    do {
      try write(Data(value.utf8), to: url)
    } catch {
      throw OpenROADProcessInteroperabilityError.fileSystemFailure(
        path: url.path,
        reason: error.localizedDescription
      )
    }
  }

  private func write(_ value: Data, to url: URL) throws {
    do { try value.write(to: url, options: .atomic) }
    catch {
      throw OpenROADProcessInteroperabilityError.fileSystemFailure(
        path: url.path, reason: error.localizedDescription)
    }
  }

  private func makeInputReferences(
    request: OpenROADProcessRequest
  ) throws -> [ArtifactReference] {
    var references = [try reference(
      request.executableURL,
      role: .input,
      kind: .other,
      format: .unknown
    )]
    references.append(try reference(
      request.technologyLEFURL,
      role: .input,
      kind: .technology,
      format: .lef
    ))
    for libraryURL in request.libraryLEFURLs {
      references.append(try reference(
        libraryURL,
        role: .input,
        kind: .technology,
        format: .lef
      ))
    }
    references.append(try reference(
      request.inputDEFURL,
      role: .input,
      kind: .layout,
      format: .def
    ))
    return references
  }

  private func reference(
    _ url: URL,
    role: ArtifactRole,
    kind: ArtifactKind,
    format: ArtifactFormat
  ) throws -> ArtifactReference {
    do {
      return try artifactReferencer.reference(
        ArtifactLocator(
          location: try ArtifactLocation(fileURL: url),
          role: role,
          kind: kind,
          format: format
        ),
        relativeTo: nil
      )
    } catch {
      throw OpenROADProcessInteroperabilityError.artifactFailure(error.localizedDescription)
    }
  }

  private func verifyExecutableDigest(
    _ executableURL: URL,
    expected: ContentDigest
  ) throws {
    let observed = try reference(
      executableURL,
      role: .input,
      kind: .other,
      format: .unknown
    )
    guard observed.digest == expected else {
      throw OpenROADProcessInteroperabilityError.executableChangedDuringExecution(
        executableURL.path
      )
    }
  }

  private func verifyUnchangedInputs(
    request: OpenROADProcessRequest,
    initialReferences: [ArtifactReference],
    executableDigest: ContentDigest
  ) throws {
    let finalReferences = try makeInputReferences(request: request)
    guard finalReferences[0].digest == executableDigest else {
      throw OpenROADProcessInteroperabilityError.executableChangedDuringExecution(
        request.executableURL.path
      )
    }
    for index in 1..<initialReferences.count {
      let initial = initialReferences[index]
      let final = finalReferences[index]
      guard initial.digest == final.digest, initial.byteCount == final.byteCount else {
        throw OpenROADProcessInteroperabilityError.inputChangedDuringExecution(
          inputURLs(request)[index].path(percentEncoded: false)
        )
      }
    }
  }

  private func inputURLs(_ request: OpenROADProcessRequest) -> [URL] {
    [request.executableURL, request.technologyLEFURL]
      + request.libraryLEFURLs
      + [request.inputDEFURL]
  }

  private func makeProvenance(
    request: OpenROADProcessRequest,
    tool: ProducerIdentity,
    adapter: ProducerIdentity,
    inputs: [ArtifactReference],
    driverReference: ArtifactReference,
    executionArguments: [String],
    runDirectoryURL: URL,
    startedAt: Date,
    completedAt: Date
  ) throws -> ExecutionProvenance {
    do {
      let invocation = try ExecutionInvocation.externalProcess(
        executable: request.executableURL.path,
        arguments: executionArguments,
        workingDirectory: runDirectoryURL.path
      )
      return try ExecutionProvenance(
        producer: tool,
        supportingTools: [adapter],
        inputs: inputs,
        invocation: invocation,
        environment: try environmentFingerprint(request.environment),
        configurationDigest: driverReference.digest,
        startedAt: startedAt,
        completedAt: completedAt
      )
    } catch {
      throw OpenROADProcessInteroperabilityError.provenanceFailure(error.localizedDescription)
    }
  }

  private func makeAdapterIdentity() throws -> ProducerIdentity {
    do {
      return try ProducerIdentity(
        kind: .library,
        identifier: "lsi.openroad-process-interoperability",
        version: "1"
      )
    } catch {
      throw OpenROADProcessInteroperabilityError.provenanceFailure(error.localizedDescription)
    }
  }

  private func environmentFingerprint(
    _ environment: [String: String]?
  ) throws -> ExecutionEnvironmentFingerprint {
    let environmentDigest: ContentDigest?
    if let environment {
      let manifest = environment.keys.sorted().map { key in
        "\(key)=\(environment[key] ?? "")"
      }.joined(separator: "\u{0}")
      environmentDigest = try digester.digest(
        data: Data(manifest.utf8),
        using: .sha256
      )
    } else {
      environmentDigest = nil
    }
    return try ExecutionEnvironmentFingerprint(
      platform: ProcessInfo.processInfo.operatingSystemVersionString,
      architecture: Self.architecture,
      toolchain: "OpenROAD CLI",
      environmentDigest: environmentDigest
    )
  }

  private static var architecture: String {
    #if arch(arm64)
    "arm64"
    #elseif arch(x86_64)
    "x86_64"
    #else
    "unknown"
    #endif
  }
}
