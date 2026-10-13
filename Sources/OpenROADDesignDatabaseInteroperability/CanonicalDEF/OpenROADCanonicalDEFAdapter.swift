import CircuiteFoundation
import CircuiteFoundationCrypto
import CircuiteFoundationFoundation
import DesignDatabaseCore
import Foundation
import OpenROADInteroperability
import PhysicalDesignDatabaseRuntimeAdapter
import PhysicalDesignDatabaseSchema

public struct OpenROADCanonicalDEFAdapter: OpenROADCanonicalDEFInteroperating {
    public init() {}

    public func prepareImport(_ data: Data, sourceArtifact: ArtifactReference,
        dependencyContext: PhysicalDatabaseState, baseSnapshot: any DesignReadSnapshotReading,
        segmentID: DesignMutationPlanSegmentID, maximumDEFByteCount: UInt64) throws -> OpenROADCanonicalDEFPreparation {
        guard maximumDEFByteCount > 0 else { throw OpenROADCanonicalDEFError.invalidByteBudget }
        guard UInt64(data.count) <= maximumDEFByteCount else {
            throw OpenROADCanonicalDEFError.byteBudgetExceeded(limit: maximumDEFByteCount, requested: UInt64(data.count))
        }
        let digest = try SHA256ContentDigester().digest(data: data, using: .sha256)
        guard sourceArtifact.descriptor.role == .input,
              sourceArtifact.descriptor.kind == .layout,
              sourceArtifact.descriptor.format == .def,
              sourceArtifact.digest == digest,
              sourceArtifact.byteCount == UInt64(data.count) else {
            throw OpenROADCanonicalDEFError.sourceArtifactMismatch
        }
        guard dependencyContext.sourceLogic.sourceRevision == baseSnapshot.revision,
              dependencyContext.sourcePDK.sourceRevision == baseSnapshot.revision,
              dependencyContext.sourceLibrary.sourceRevision == baseSnapshot.revision else {
            throw OpenROADCanonicalDEFError.dependencyRevisionMismatch
        }
        let roots = [
            (try dependencyContext.sourceLogic.sourceFacet.designFacetID, dependencyContext.sourceLogic.sourceRootDigest),
            (try dependencyContext.sourcePDK.sourceFacet.designFacetID, dependencyContext.sourcePDK.sourceRootDigest),
            (try dependencyContext.sourceLibrary.sourceFacet.designFacetID, dependencyContext.sourceLibrary.sourceRootDigest)
        ]
        for (facet, expected) in roots {
            guard baseSnapshot.facetRoots.first(where: { $0.facetID == facet })?.digest == expected else {
                throw OpenROADCanonicalDEFError.dependencyRootMismatch(facet)
            }
        }
        let imported = try OpenROADDEFBridge().importDEF(data, requiresSemanticCompleteness: true)
        let state = try PhysicalDatabaseState(
            sourceLogic: dependencyContext.sourceLogic, sourcePDK: dependencyContext.sourcePDK,
            sourceLibrary: dependencyContext.sourceLibrary, sourceArtifact: sourceArtifact,
            snapshot: imported.snapshot, metadata: dependencyContext.metadata)
        let plan = try PhysicalDatabaseMutationPlanCompiler().compile(state,
            segmentID: segmentID, databaseID: baseSnapshot.revision.databaseID,
            baseRevision: baseSnapshot.revision, designSchemaBundleDigest: baseSnapshot.designSchemaBundleDigest,
            dependencyRootDigest: baseSnapshot.dependencyRootDigest,
            semanticDependencyGraphDigest: baseSnapshot.semanticDependencyGraphDigest,
            sourceEvidenceDigest: digest)
        return OpenROADCanonicalDEFPreparation(importedDEF: imported, state: state, plan: plan)
    }

    public func publish(_ preparation: OpenROADCanonicalDEFPreparation, operationID: DesignDatabaseOperationID,
        to handle: any DesignDatabaseHandle, readBudget: PhysicalDatabaseReadBudget) async throws -> OpenROADCanonicalDEFPublication {
        guard handle.databaseID == preparation.plan.databaseID else {
            throw OpenROADCanonicalDEFError.destinationDatabaseMismatch
        }
        let submission = DesignCommitSubmission(operationID: operationID, plan: preparation.plan,
            requestDigest: try DesignMutationPlanDigest.request(operationID: operationID,
                planDigest: preparation.plan.planDigest, using: SHA256ContentDigester()))
        let receipt: DesignCommitReceipt
        switch try await handle.submit(submission) {
        case .committed(let value): receipt = value
        case .rejected(let value): throw OpenROADCanonicalDEFError.publicationRejected(value)
        case .outcomeUnknown(let value): throw OpenROADCanonicalDEFError.publicationOutcomeUnknown(value)
        }
        do {
            let state = try await readCandidate(at: receipt.candidateRevision, from: handle, budget: readBudget)
            guard state == preparation.state else { throw OpenROADCanonicalDEFError.candidateStateMismatch }
            return OpenROADCanonicalDEFPublication(receipt: receipt, state: state)
        } catch {
            throw OpenROADCanonicalDEFError.committedCandidateUnverified(receipt: receipt, cause: error)
        }
    }

    public func readCandidate(at revision: DesignRevisionReference, from handle: any DesignDatabaseHandle,
        budget: PhysicalDatabaseReadBudget) async throws -> PhysicalDatabaseState {
        let snapshot = try await handle.openSnapshot(at: revision)
        let read: PhysicalSnapshotState
        do { read = try await PhysicalDesignDatabaseSnapshotReader().readState(from: snapshot, budget: budget) }
        catch {
            _ = await snapshot.close()
            throw error
        }
        _ = await snapshot.close()
        guard read.invalidation == nil else { throw OpenROADCanonicalDEFError.candidateDependenciesInvalidated }
        guard let state = read.physical else { throw OpenROADCanonicalDEFError.candidateStateUnavailable }
        return state
    }
}
