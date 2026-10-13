import CircuiteFoundation
import CircuiteFoundationCrypto
import CircuiteFoundationFoundation
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import Foundation
import LogicDesignDatabaseRuntimeAdapter
import LogicDesignDatabaseSchema
import OpenDBDesignDatabaseRuntimeAdapter
import OpenDBDesignDatabaseSchema
import OpenROADDesignDatabaseInteroperability
import OpenROADInteroperability
import PDKDesignDatabaseRuntimeAdapter
import PDKDesignDatabaseSchema
import PhysicalDesignCore
import PhysicalDesignDatabaseRuntimeAdapter
import PhysicalDesignDatabaseSchema
import SignoffToolSupport
import StandardCellLibraryDesignDatabaseRuntimeAdapter
import StandardCellLibraryDesignDatabaseSchema
import Testing

@Suite("Canonical DEF interoperability", .timeLimit(.minutes(2)))
struct OpenROADCanonicalDEFPreparationTests {
    @Test
    func publicSQLiteCandidatePublicationRefusalCLIAndReload() async throws {
        let environment = ProcessInfo.processInfo.environment
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("eda-canonical-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { do { try FileManager.default.removeItem(at: directory) } catch { Issue.record("Fixture cleanup failed: \(error)") } }
        let sqlite = directory.appendingPathComponent("database.sqlite")
        let registration = try DesignDatabaseRuntimeRegistrationBuilder().build(schemaVersion: Schema.Version(1, 0, 0),
            contributions: [try LogicDesignDatabaseRuntimeAdapter().contribution(),
                try PDKDesignDatabaseRuntimeAdapter().contribution(),
                try StandardCellLibraryDesignDatabaseRuntimeAdapter().contribution(),
                try PhysicalDesignDatabaseRuntimeAdapter().contribution(),
                try OpenDBDesignDatabaseRuntimeAdapter().contribution()])
        let locator = try DesignDatabaseLocator(namespace: "tests", segments: ["eda-canonical"])
        let databaseID = try DesignDatabaseID(high: 91, low: 92)
        let scope = try DesignAuthorizationSubjectScopeID(high: 93, low: 94)
        let provider = DesignDatabaseRuntimeProvider(registration: registration,
            containerProvider: EDATestSQLiteProvider(path: sqlite.path), authorizationSubjectScopeID: scope,
            creationRequestedAuthorization: DesignDatabaseAuthorizationGrantSet([.read, .proposeCandidate, .inspectOwnOperationOutcome]),
            authorizer: EDATestAuthorizer())
        let genesisRequest = try DesignDatabaseRuntimeGenesisRequest(locator: locator, databaseID: databaseID,
            genesisRevisionID: DesignRevisionID(high: 0, low: 1), authorizationSubjectScopeID: scope,
            operationID: DesignDatabaseOperationID(rawValue: "create-eda"), declaredFeatureCapabilities: DesignCapabilitySet([]),
            initialSchemaBundle: registration.designSchemaBundle, registrationDigest: registration.registrationDigest)
        let handle = try await provider.create(DesignDatabaseCreateRequest(locator: locator, databaseID: databaseID,
            genesisRevisionID: genesisRequest.genesisRevisionID, operationID: genesisRequest.operationID,
            initialSchemaBundle: registration.designSchemaBundle, declaredFeatureCapabilities: DesignCapabilitySet([]),
            requestDigest: genesisRequest.requestDigest))
        defer { _ = await handle.close(); _ = await provider.close() }
        let inputs = try EDATypedDependencyFixture()
        let pdk = try await publish(.pdk(inputs.pdk), at: handle.genesisRevision, operation: "pdk", handle: handle)
        let pdkRoot = try await root(PDKDatabaseFacet.process.designFacetID, at: pdk.candidateRevision, handle: handle)
        let library = try StandardCellLibraryState(libraryID: "fixture-library", pdk: inputs.pdk,
            sourcePDK: PDKDatabaseFacetSourceBinding(sourceRevision: pdk.candidateRevision, sourceRootDigest: pdkRoot), views: inputs.views)
        let libraryReceipt = try await publish(.library(library), at: pdk.candidateRevision, operation: "library", handle: handle)
        let rtl = try await publish(.logic(.rtl(inputs.rtl)), at: libraryReceipt.candidateRevision, operation: "rtl", handle: handle)
        let rtlRoot = try await root(LogicDatabaseFacet.rtl.designFacetID, at: rtl.candidateRevision, handle: handle)
        let gate = try await publish(.logic(.gate(inputs.gate, sourceRTL: LogicDatabaseFacetSourceBinding(
            sourceRevision: rtl.candidateRevision, sourceFacet: .rtl, sourceRootDigest: rtlRoot))),
            at: rtl.candidateRevision, operation: "gate", handle: handle)
        let gateRoot = try await root(LogicDatabaseFacet.gate.designFacetID, at: gate.candidateRevision, handle: handle)
        let libraryRoot = try await root(StandardCellLibraryDatabaseFacet.library.designFacetID, at: gate.candidateRevision, handle: handle)
        let snapshotValue = PhysicalDesignSnapshot(topCell: "top", unitsPerMicron: 1000,
            die: .init(x: 0, y: 0, width: 100000, height: 100000),
            cells: [.init(id: "U1", master: "nmos", x: 1000, y: 2000, width: 1000, height: 2000)])
        let exported = try OpenROADDEFBridge().export(snapshotValue)
        let artifact = try ArtifactReference(digest: exported.digest, byteCount: UInt64(exported.data.count),
            descriptor: ArtifactDescriptor(role: .input, kind: .layout, format: .def))
        let context = try PhysicalDatabaseState(sourceLogic: LogicDatabaseExactFacetBinding(sourceRevision: gate.candidateRevision,
            sourceFacet: .gate, sourceRootDigest: gateRoot), sourcePDK: PDKDatabaseFacetSourceBinding(
                sourceRevision: gate.candidateRevision, sourceRootDigest: pdkRoot),
            sourceLibrary: StandardCellLibraryFacetSourceBinding(sourceRevision: gate.candidateRevision, sourceRootDigest: libraryRoot),
            sourceArtifact: artifact, snapshot: snapshotValue)
        let adapter: any OpenROADCanonicalDEFInteroperating = OpenROADCanonicalDEFAdapter()
        let base = try await handle.openSnapshot(at: gate.candidateRevision)
        defer { _ = await base.close() }
        let preparation = try adapter.prepareImport(exported.data, sourceArtifact: artifact, dependencyContext: context,
            baseSnapshot: base, segmentID: DesignMutationPlanSegmentID(rawValue: "physical"),
            maximumDEFByteCount: UInt64(exported.data.count))
        do {
            _ = try adapter.prepareImport(exported.data, sourceArtifact: artifact, dependencyContext: context,
                baseSnapshot: base, segmentID: DesignMutationPlanSegmentID(rawValue: "too-small"), maximumDEFByteCount: 1)
            Issue.record("Byte budget must refuse")
        } catch OpenROADCanonicalDEFError.byteBudgetExceeded {}
        var changed = exported.data; changed.append(32)
        do {
            _ = try adapter.prepareImport(changed, sourceArtifact: artifact, dependencyContext: context,
                baseSnapshot: base, segmentID: DesignMutationPlanSegmentID(rawValue: "changed"), maximumDEFByteCount: UInt64(changed.count))
            Issue.record("Changed source identity must refuse")
        } catch OpenROADCanonicalDEFError.sourceArtifactMismatch {}
        let wrong = try PhysicalDatabaseState(sourceLogic: context.sourceLogic, sourcePDK: context.sourcePDK,
            sourceLibrary: StandardCellLibraryFacetSourceBinding(sourceRevision: gate.candidateRevision,
                sourceRootDigest: artifact.digest), sourceArtifact: artifact, snapshot: snapshotValue)
        do {
            _ = try adapter.prepareImport(exported.data, sourceArtifact: artifact, dependencyContext: wrong,
                baseSnapshot: base, segmentID: DesignMutationPlanSegmentID(rawValue: "wrong-root"), maximumDEFByteCount: UInt64(exported.data.count))
            Issue.record("Wrong exact dependency root must refuse")
        } catch OpenROADCanonicalDEFError.dependencyRootMismatch {}
        let bytes = try PhysicalDatabaseCanonicalCodec.encode(preparation.state)
        let budget = try PhysicalDatabaseReadBudget(maximumPageCount: 1, pageFetchLimit: 1, maximumDocumentByteCount: bytes.count)
        let published = try await adapter.publish(preparation, operationID: DesignDatabaseOperationID(rawValue: "api-physical"),
            to: handle, readBudget: budget)
        #expect(published.state == preparation.state)
        #expect(published.receipt.candidateRevision != handle.genesisRevision)
        #expect(try await handle.resolve(.named(.main)) == handle.genesisRevision)
        #expect(try await adapter.readCandidate(at: published.receipt.candidateRevision, from: handle, budget: budget) == published.state)
        do {
            _ = try await adapter.publish(preparation, operationID: DesignDatabaseOperationID(rawValue: "api-too-small-read"),
                to: handle, readBudget: PhysicalDatabaseReadBudget(maximumPageCount: 1, pageFetchLimit: 1, maximumDocumentByteCount: 1))
            Issue.record("Committed candidate read budget must refuse with the receipt retained")
        } catch let error as OpenROADCanonicalDEFError {
            guard case .committedCandidateUnverified(let receipt, let cause) = error else { throw error }
            #expect(cause is PhysicalDatabaseReadError)
            #expect(try await adapter.readCandidate(at: receipt.candidateRevision, from: handle, budget: budget) == published.state)
        }
        #expect(await base.close() == .closed)
        #expect(await handle.close() == .closed)
        #expect(await provider.close() == .closed)
        guard let cliPath = environment["EDA_INTEROPERABILITY_CLI"] else { throw EDATestFailure.missingCLI }
        let def = directory.appendingPathComponent("source.def"); try exported.data.write(to: def)
        let wire = EDACLIWireInput(sqlitePath: sqlite.path, locator: locator, databaseID: databaseID, subjectScopeID: scope,
            revision: gate.candidateRevision, operationID: try DesignDatabaseOperationID(rawValue: "cli-physical"),
            segmentID: try DesignMutationPlanSegmentID(rawValue: "physical"), maximumDEFByteCount: UInt64(exported.data.count),
            maximumReadPageCount: 1, readPageFetchLimit: 1, maximumReadDocumentByteCount: bytes.count,
            dependencyContext: context, defPath: def.path, bindingSet: nil)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let input = directory.appendingPathComponent("command.json"); let inputData = try encoder.encode(wire); try inputData.write(to: input)
        let capture = directory.appendingPathComponent("capture", isDirectory: true)
        try await runCLI(cliPath, command: "canonical-publish", input: input, output: capture, maximum: inputData.count)
        let decoded = try JSONDecoder().decode(PhysicalDatabaseState.self, from: Data(contentsOf: capture.appendingPathComponent("physical-state.json")))
        #expect(decoded == preparation.state)
        let receipt = try JSONDecoder().decode(DesignCommitReceipt.self, from: Data(contentsOf: capture.appendingPathComponent("receipt.json")))
        let capturedMain = try JSONDecoder().decode(DesignRevisionReference.self, from: Data(contentsOf: capture.appendingPathComponent("main-reference.json")))
        #expect(capturedMain == handle.genesisRevision)
        let blockedCapture = directory.appendingPathComponent("blocked-capture", isDirectory: true)
        async let installedCaptureFailure = blockPlanCapture(in: blockedCapture)
        let failedProcess = Process(); failedProcess.executableURL = URL(fileURLWithPath: cliPath)
        failedProcess.arguments = ["canonical-publish", input.path, blockedCapture.path, String(inputData.count)]
        let failedCapture = try await TimedProcessRunner(timeoutSeconds: 45,
            maximumOutputByteCount: 262144, cleanupTimeoutSeconds: 2).run(process: failedProcess, control: nil)
        let installed = try await installedCaptureFailure
        #expect(installed)
        #expect(failedCapture.exitCode == 1)
        let failureRecord = try JSONDecoder().decode([String: String].self, from: failedCapture.standardErrorData)
        #expect(failureRecord["code"] == "committed_candidate_unverified")
        let retainedReceipt = try JSONDecoder().decode(DesignCommitReceipt.self,
            from: Data(try #require(failureRecord["receipt"]).utf8))
        #expect(retainedReceipt == receipt)
        try failedCapture.standardErrorData.write(to: directory.appendingPathComponent("capture-failure.json"))
        let reload = EDACLIWireInput(sqlitePath: sqlite.path, locator: locator, databaseID: databaseID, subjectScopeID: scope,
            revision: receipt.candidateRevision, operationID: wire.operationID, segmentID: wire.segmentID,
            maximumDEFByteCount: wire.maximumDEFByteCount, maximumReadPageCount: 1, readPageFetchLimit: 1,
            maximumReadDocumentByteCount: bytes.count, dependencyContext: nil, defPath: nil, bindingSet: nil)
        let reloadInput = directory.appendingPathComponent("reload.json"); let reloadData = try encoder.encode(reload); try reloadData.write(to: reloadInput)
        let reloadOutput = directory.appendingPathComponent("reload", isDirectory: true)
        try await runCLI(cliPath, command: "canonical-read", input: reloadInput, output: reloadOutput, maximum: reloadData.count)
        #expect(try JSONDecoder().decode(PhysicalDatabaseState.self, from: Data(contentsOf: reloadOutput.appendingPathComponent("physical-state.json"))) == decoded)
        let binding = try OpenDBCompatibilityBindingSet(sourceScopeDigest: artifact.digest, sourceArtifact: artifact,
            bindings: [OpenDBCompatibilityBinding(sourceOID: "fixture-oid-U1", sourceObjectKind: "dbInst",
                canonicalFacetID: PhysicalDatabaseFacet.implementation.designFacetID,
                canonicalObjectKind: "physical-cell", canonicalObjectID: "U1",
                canonicalObjectContentDigest: SHA256ContentDigester().digest(data: encoder.encode(preparation.state.snapshot.cells[0]), using: .sha256))])
        let bindingData = try OpenDBCompatibilityCanonicalCodec.encode(binding)
        let bindingWire = EDACLIWireInput(sqlitePath: sqlite.path, locator: locator, databaseID: databaseID, subjectScopeID: scope,
            revision: gate.candidateRevision, operationID: try DesignDatabaseOperationID(rawValue: "cli-bindings"),
            segmentID: try DesignMutationPlanSegmentID(rawValue: "bindings"), maximumDEFByteCount: wire.maximumDEFByteCount,
            maximumReadPageCount: 1, readPageFetchLimit: 1, maximumReadDocumentByteCount: bindingData.count,
            dependencyContext: nil, defPath: nil, bindingSet: binding)
        let bindingInput = directory.appendingPathComponent("binding-input.json"); let bindingInputData = try encoder.encode(bindingWire)
        try bindingInputData.write(to: bindingInput)
        let bindingOutput = directory.appendingPathComponent("binding-capture", isDirectory: true)
        try await runCLI(cliPath, command: "compatibility-publish", input: bindingInput, output: bindingOutput, maximum: bindingInputData.count)
        #expect(try JSONDecoder().decode(OpenDBCompatibilityBindingSet.self, from: Data(contentsOf: bindingOutput.appendingPathComponent("binding-set.json"))) == binding)
        #expect(try String(contentsOf: bindingOutput.appendingPathComponent("classification.txt"), encoding: .utf8) == "compatibility-identity-binding-only\n")
        if let evidence = environment["EDA_INTEROPERABILITY_EVIDENCE_ROOT"] {
            let retained = URL(fileURLWithPath: evidence, isDirectory: true).appendingPathComponent("canonical-capture", isDirectory: true)
            try FileManager.default.copyItem(at: directory.appendingPathComponent("capture-failure.json"),
                to: retained.deletingLastPathComponent().appendingPathComponent("capture-failure.json"))
            try FileManager.default.copyItem(at: capture, to: retained)
            try FileManager.default.copyItem(at: reloadOutput, to: retained.deletingLastPathComponent().appendingPathComponent("canonical-reload"))
            try FileManager.default.copyItem(at: bindingOutput, to: retained.deletingLastPathComponent().appendingPathComponent("compatibility-capture"))
        }
    }

    private func blockPlanCapture(in output: URL) async throws -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(5))
        while clock.now < deadline {
            try Task.checkCancellation()
            if FileManager.default.fileExists(atPath: output.path) {
                // The command has exclusively created its leaf, but has not yet completed database publication.
                do { try FileManager.default.createDirectory(at: output.appendingPathComponent("plan.json"), withIntermediateDirectories: false) }
                catch { return false }
                return true
            }
            try await Task.sleep(for: .milliseconds(1))
        }
        return false
    }

    private func root(_ facet: DesignFacetID, at revision: DesignRevisionReference,
        handle: any DesignDatabaseHandle) async throws -> ContentDigest {
        let snapshot = try await handle.openSnapshot(at: revision)
        defer { _ = await snapshot.close() }
        guard let digest = snapshot.facetRoots.first(where: { $0.facetID == facet })?.digest else { throw EDATestFailure.expectedRoot }
        return digest
    }
    private func publish(_ value: EDATestMutation, at revision: DesignRevisionReference, operation: String,
        handle: any DesignDatabaseHandle) async throws -> DesignCommitReceipt {
        let snapshot = try await handle.openSnapshot(at: revision)
        let plan: DesignMutationPlan
        do { plan = try await value.compile(at: snapshot); _ = await snapshot.close() }
        catch { _ = await snapshot.close(); throw error }
        let operationID = try DesignDatabaseOperationID(rawValue: operation)
        let result = try await handle.submit(DesignCommitSubmission(operationID: operationID, plan: plan,
            requestDigest: DesignMutationPlanDigest.request(operationID: operationID, planDigest: plan.planDigest,
                using: SHA256ContentDigester())))
        guard case .committed(let receipt) = result else { throw EDATestFailure.expectedCommit }
        return receipt
    }
    private func runCLI(_ executable: String, command: String, input: URL, output: URL, maximum: Int) async throws {
        let process = Process(); process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = [command, input.path, output.path, String(maximum)]
        let runner: any TimedProcessRunning = TimedProcessRunner(timeoutSeconds: 45,
            maximumOutputByteCount: 262144, cleanupTimeoutSeconds: 2)
        let result = try await runner.run(process: process, control: nil)
        #expect(result.exitCode == 0, "CLI stdout: \(result.standardOutput); stderr: \(result.standardError)")
    }
}
