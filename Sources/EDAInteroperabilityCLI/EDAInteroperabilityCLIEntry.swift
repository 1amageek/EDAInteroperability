import CircuiteFoundation
import CircuiteFoundationCrypto
import CircuiteFoundationFoundation
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import Foundation
import Darwin
import LogicDesignDatabaseRuntimeAdapter
import OpenDBDesignDatabaseRuntimeAdapter
import OpenDBDesignDatabaseSchema
import OpenROADProcessInteroperability
import SignoffToolSupport
import OpenROADDesignDatabaseInteroperability
import PDKDesignDatabaseRuntimeAdapter
import PhysicalDesignDatabaseRuntimeAdapter
import StandardCellLibraryDesignDatabaseRuntimeAdapter
import XLSInteroperability

@main
struct EDAInteroperabilityCLIEntry {
    static func main() async {
        do { try await run() }
        catch {
            var record: [String: String] = ["status": "failed", "message": String(describing: error)]
            if let receipt = knownReceipt(from: error) {
                record["code"] = "committed_candidate_unverified"
                do { record["receipt"] = String(decoding: try JSONEncoder().encode(receipt), as: UTF8.self) }
                catch { record["receiptEncodingFailure"] = String(describing: error) }
            } else { record["code"] = "interoperability_command_failed" }
            do { try FileHandle.standardError.write(contentsOf: JSONEncoder().encode(record)) }
            catch { print("Failed to retain command failure: \(error)") }
            exit(1)
        }
    }

    private static func run() async throws {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if arguments == ["--help"] {
            print("eda-interoperability <canonical-publish|canonical-read|compatibility-publish|xls-import|process-def> <input> <output-directory> <maximum-input-bytes>")
            return
        }
        guard arguments.count == 4, let maximumInputBytes = UInt64(arguments[3]),
              maximumInputBytes > 0, maximumInputBytes < UInt64(Int.max) else { throw EDACommandError.invalidArguments }
        let inputURL = URL(fileURLWithPath: arguments[1])
        let outputURL = URL(fileURLWithPath: arguments[2], isDirectory: true)
        let input = try readBounded(inputURL, maximum: maximumInputBytes)
        let created = outputURL.path.withCString { Darwin.mkdir($0, S_IRWXU) }
        guard created == 0 else { throw EDACommandError.invalidInput("Capture directory must be a new leaf: \(outputURL.path)") }
        if arguments[0] == "xls-import" {
            try capture(try XLSIRImporter().importIR(input), name: "xls-import.json", directory: outputURL)
            return
        }
        if arguments[0] == "process-def" {
            let request = try JSONDecoder().decode(EDAProcessCommandInput.self, from: input)
            let runner: any TimedProcessRunning = TimedProcessRunner(timeoutSeconds: request.timeoutSeconds,
                maximumOutputByteCount: request.maximumOutputByteCount, cleanupTimeoutSeconds: request.cleanupTimeoutSeconds)
            let executor: any OpenROADProcessExecuting = OpenROADProcessExecutor(processRunner: runner)
            let command = try OpenROADProcessRequest(maximumOutputDEFByteCount: request.maximumOutputDEFByteCount,
                executionPlan: InteroperabilityExecutionPlan(backend: .external(.openROAD), purpose: .compatibility),
                executableURL: URL(fileURLWithPath: request.executablePath),
                technologyLEFURL: URL(fileURLWithPath: request.technologyLEFPath),
                libraryLEFURLs: request.libraryLEFPaths.map { URL(fileURLWithPath: $0) },
                inputDEFURL: URL(fileURLWithPath: request.inputDEFPath),
                outputDirectoryURL: URL(fileURLWithPath: request.outputDirectoryPath, isDirectory: true),
                runIdentifier: request.runIdentifier, environment: request.environment)
            do {
                let result = try await executor.execute(command, control: nil)
                try capture(result, name: "openroad-process.json", directory: outputURL)
            } catch let failure as OpenROADProcessInteroperabilityError {
                if case .ownedProcessFailure(_, let processFailure, _, _, _) = failure,
                   let cleanup = processFailure.cleanupHandle {
                    do { try await cleanup.close(timeoutSeconds: request.cleanupTimeoutSeconds) }
                    catch { throw EDACommandError.cleanupFailed(primary: failure, failures: [String(describing: error)]) }
                }
                throw failure
            }
            return
        }
        let request = try JSONDecoder().decode(EDADatabaseCommandInput.self, from: input)
        let registration = try DesignDatabaseRuntimeRegistrationBuilder().build(
            schemaVersion: Schema.Version(1, 0, 0), contributions: [
                try LogicDesignDatabaseRuntimeAdapter().contribution(),
                try PDKDesignDatabaseRuntimeAdapter().contribution(),
                try StandardCellLibraryDesignDatabaseRuntimeAdapter().contribution(),
                try PhysicalDesignDatabaseRuntimeAdapter().contribution(),
                try OpenDBDesignDatabaseRuntimeAdapter().contribution()])
        let provider = DesignDatabaseRuntimeProvider(registration: registration,
            containerProvider: EDASQLiteContainerProvider(path: request.sqlitePath),
            authorizationSubjectScopeID: request.subjectScopeID,
            creationRequestedAuthorization: EDALocalOperatorAuthorizer.allowed,
            authorizer: EDALocalOperatorAuthorizer(subjectScopeID: request.subjectScopeID))
        let handle: any DesignDatabaseHandle
        do {
            handle = try await provider.open(DesignDatabaseOpenRequest(locator: request.locator,
                expectedDatabaseID: request.databaseID, requiredFeatureCapabilities: DesignCapabilitySet([]),
                requestedAuthorization: EDALocalOperatorAuthorizer.allowed))
        } catch {
            let cleanup = await provider.close()
            if case .cleanupFailed(let reason) = cleanup { throw EDACommandError.cleanupFailed(primary: error, failures: [reason]) }
            throw error
        }
        do {
            try await runDatabaseCommand(arguments[0], request: request, handle: handle, output: outputURL)
        } catch {
            let primary = error
            let failures = await close(handle: handle, provider: provider)
            if !failures.isEmpty { throw EDACommandError.cleanupFailed(primary: primary, failures: failures) }
            throw primary
        }
        let failures = await close(handle: handle, provider: provider)
        if !failures.isEmpty { throw EDACommandError.cleanupFailed(primary: nil, failures: failures) }
    }

    private static func runDatabaseCommand(_ command: String, request: EDADatabaseCommandInput,
        handle: any DesignDatabaseHandle, output: URL) async throws {
        let adapter: any OpenROADCanonicalDEFInteroperating = OpenROADCanonicalDEFAdapter()
        let budget = try PhysicalDatabaseReadBudget(maximumPageCount: request.maximumReadPageCount,
            pageFetchLimit: request.readPageFetchLimit, maximumDocumentByteCount: request.maximumReadDocumentByteCount)
        if command == "canonical-read" {
            let state = try await adapter.readCandidate(at: request.revision, from: handle, budget: budget)
            try capture(state, name: "physical-state.json", directory: output)
            try Data("canonical-physical-candidate\n".utf8).write(to: output.appendingPathComponent("classification.txt"))
            return
        }
        let snapshot = try await handle.openSnapshot(at: request.revision)
        var committedReceipt: DesignCommitReceipt?
        do {
            if command == "canonical-publish" {
                guard let context = request.dependencyContext, let path = request.defPath else {
                    throw EDACommandError.invalidInput("Canonical publication requires exact dependency context and DEF")
                }
                let data = try readBounded(URL(fileURLWithPath: path), maximum: request.maximumDEFByteCount)
                let source = try ArtifactReference(digest: SHA256ContentDigester().digest(data: data, using: .sha256),
                    byteCount: UInt64(data.count), descriptor: ArtifactDescriptor(role: .input, kind: .layout, format: .def))
                let preparation = try adapter.prepareImport(data, sourceArtifact: source, dependencyContext: context,
                    baseSnapshot: snapshot, segmentID: request.segmentID, maximumDEFByteCount: request.maximumDEFByteCount)
                _ = await snapshot.close()
                let publication = try await adapter.publish(preparation, operationID: request.operationID, to: handle, readBudget: budget)
                committedReceipt = publication.receipt
                try capture(preparation.plan, name: "plan.json", directory: output)
                try capture(publication.receipt, name: "receipt.json", directory: output)
                try capture(publication.state, name: "physical-state.json", directory: output)
                try Data("canonical-physical-candidate\n".utf8).write(to: output.appendingPathComponent("classification.txt"))
            } else if command == "compatibility-publish" {
                guard let binding = request.bindingSet else { throw EDACommandError.invalidInput("Binding set is required") }
                let plan = try OpenDBCompatibilityMutationPlanCompiler().compile(binding, segmentID: request.segmentID,
                    databaseID: handle.databaseID, baseRevision: snapshot.revision,
                    designSchemaBundleDigest: snapshot.designSchemaBundleDigest,
                    dependencyRootDigest: snapshot.dependencyRootDigest,
                    semanticDependencyGraphDigest: snapshot.semanticDependencyGraphDigest,
                    sourceEvidenceDigest: binding.sourceArtifact.digest)
                _ = await snapshot.close()
                let result = try await handle.submit(DesignCommitSubmission(operationID: request.operationID, plan: plan,
                    requestDigest: DesignMutationPlanDigest.request(operationID: request.operationID,
                        planDigest: plan.planDigest, using: SHA256ContentDigester())))
                guard case .committed(let receipt) = result else { throw EDACommandError.publicationRefused(String(describing: result)) }
                committedReceipt = receipt
                let candidate = try await handle.openSnapshot(at: receipt.candidateRevision)
                let stored: OpenDBCompatibilityBindingSet?
                do {
                    stored = try await OpenDBDesignDatabaseSnapshotReader().readBindings(from: candidate,
                        budget: OpenDBCompatibilityReadBudget(maximumPageCount: request.maximumReadPageCount,
                            pageFetchLimit: request.readPageFetchLimit,
                            maximumDocumentByteCount: UInt64(request.maximumReadDocumentByteCount)))
                } catch { _ = await candidate.close(); throw error }
                _ = await candidate.close()
                guard stored == binding else { throw EDACommandError.invalidInput("Persisted binding differs from submitted binding") }
                try capture(plan, name: "plan.json", directory: output)
                try capture(receipt, name: "receipt.json", directory: output)
                try capture(binding, name: "binding-set.json", directory: output)
                try Data("compatibility-identity-binding-only\n".utf8).write(to: output.appendingPathComponent("classification.txt"))
            } else { throw EDACommandError.invalidArguments }
            try capture(try await handle.resolve(.named(.main)), name: "main-reference.json", directory: output)
        } catch {
            _ = await snapshot.close()
            if let receipt = committedReceipt { throw EDACommandError.committedCandidateUnverified(receipt: receipt, cause: error) }
            throw error
        }
        _ = await snapshot.close()
    }

    private static func knownReceipt(from error: any Error) -> DesignCommitReceipt? {
        if let canonical = error as? OpenROADCanonicalDEFError,
           case .committedCandidateUnverified(let receipt, _) = canonical { return receipt }
        if let command = error as? EDACommandError {
            switch command {
            case .committedCandidateUnverified(let receipt, _): return receipt
            case .cleanupFailed(let primary, _):
                if let primary { return knownReceipt(from: primary) }
            default: break
            }
        }
        return nil
    }

    private static func readBounded(_ url: URL, maximum: UInt64) throws -> Data {
        guard maximum > 0, maximum < UInt64(Int.max) else { throw EDACommandError.invalidInput("Invalid input byte budget") }
        let file = try FileHandle(forReadingFrom: url)
        let bytes: Data
        do { bytes = try file.read(upToCount: Int(maximum) + 1) ?? Data() }
        catch { let primary = error; do { try file.close() } catch { throw EDACommandError.cleanupFailed(primary: primary, failures: [String(describing: error)]) }; throw primary }
        try file.close()
        guard UInt64(bytes.count) <= maximum else { throw EDACommandError.invalidInput("Input byte budget exceeded") }
        return bytes
    }
    private static func capture<Value: Encodable>(_ value: Value, name: String, directory: URL) throws {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(value).write(to: directory.appendingPathComponent(name), options: .atomic)
    }
    private static func close(handle: any DesignDatabaseHandle, provider: DesignDatabaseRuntimeProvider) async -> [String] {
        var failures: [String] = []
        if case .cleanupFailed(let reason) = await handle.close() { failures.append("handle: \(reason)") }
        if case .cleanupFailed(let reason) = await provider.close() { failures.append("provider: \(reason)") }
        return failures
    }
}
