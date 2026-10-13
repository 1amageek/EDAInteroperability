import CircuiteFoundation
import Foundation
import OpenROADProcessInteroperability
import SignoffToolSupport
import Testing

@Suite
struct GenuineOpenROADRoundTripTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["EDA_GENUINE_OPENROAD_ROOT"] != nil), .timeLimit(.minutes(2)))
    func pinnedToolThroughPublicAPIAndCLI() async throws {
        let environment = ProcessInfo.processInfo.environment
        let root = URL(fileURLWithPath: try #require(environment["EDA_GENUINE_OPENROAD_ROOT"]), isDirectory: true)
        let cli = URL(fileURLWithPath: try #require(environment["EDA_INTEROPERABILITY_CLI"]))
        let fixtures = root.appendingPathComponent("fixtures", isDirectory: true)
        let runs = root.appendingPathComponent("runs", isDirectory: true)
        let launcher = root.appendingPathComponent("openroad-launcher.py")
        // These explicit fixture-profile limits refuse excessive output; they are not library defaults.
        let runner: any TimedProcessRunning = TimedProcessRunner(timeoutSeconds: 60,
            maximumOutputByteCount: 1_048_576, cleanupTimeoutSeconds: 12)
        let executor: any OpenROADProcessExecuting = OpenROADProcessExecutor(processRunner: runner)
        let request = try OpenROADProcessRequest(maximumOutputDEFByteCount: 65_536,
            executionPlan: InteroperabilityExecutionPlan(backend: .external(.openROAD), purpose: .compatibility),
            executableURL: launcher, technologyLEFURL: fixtures.appendingPathComponent("technology.lef"),
            libraryLEFURLs: [fixtures.appendingPathComponent("library.lef")],
            inputDEFURL: fixtures.appendingPathComponent("input.def"), outputDirectoryURL: runs,
            runIdentifier: "genuine-api-final")
        let result = try await executor.execute(request, control: nil)
        #expect(result.tool.version == "v2.0-17598-ga008522d8")
        #expect(result.importedDesign.snapshot.topCell == "top")
        #expect(result.importedDesign.snapshot.cells.count == 1)
        #expect(result.importedDesign.snapshot.cells.first?.id == "U1")
        #expect(result.importedDesign.report.isSemanticallyComplete)
        try JSONEncoder().encode(result).write(to: root.appendingPathComponent("genuine-api-result.json"))

        let input: [String: Any] = ["executablePath": launcher.path,
            "technologyLEFPath": fixtures.appendingPathComponent("technology.lef").path,
            "libraryLEFPaths": [fixtures.appendingPathComponent("library.lef").path],
            "inputDEFPath": fixtures.appendingPathComponent("input.def").path,
            "outputDirectoryPath": runs.path, "runIdentifier": "genuine-cli-final",
            "maximumOutputByteCount": 1_048_576, "maximumOutputDEFByteCount": 65_536,
            "timeoutSeconds": 60, "cleanupTimeoutSeconds": 12]
        let bytes = try JSONSerialization.data(withJSONObject: input, options: [.sortedKeys])
        let inputURL = root.appendingPathComponent("genuine-cli-input.json")
        try bytes.write(to: inputURL)
        let capture = root.appendingPathComponent("captures/genuine-cli", isDirectory: true)
        let process = Process()
        process.executableURL = cli
        process.arguments = ["process-def", inputURL.path, capture.path, String(bytes.count)]
        let output = try await TimedProcessRunner(timeoutSeconds: 90,
            maximumOutputByteCount: 1_048_576, cleanupTimeoutSeconds: 12).run(process: process, control: nil)
        try output.standardOutputData.write(to: root.appendingPathComponent("genuine-cli.stdout"))
        try output.standardErrorData.write(to: root.appendingPathComponent("genuine-cli.stderr"))
        #expect(output.exitCode == 0)
        let captured = try JSONDecoder().decode(OpenROADProcessResult.self,
            from: Data(contentsOf: capture.appendingPathComponent("openroad-process.json")))
        #expect(captured.tool.version == result.tool.version)
        #expect(captured.importedDesign.snapshot == result.importedDesign.snapshot)
        #expect(captured.importedDesign.report.isSemanticallyComplete)
    }
}
