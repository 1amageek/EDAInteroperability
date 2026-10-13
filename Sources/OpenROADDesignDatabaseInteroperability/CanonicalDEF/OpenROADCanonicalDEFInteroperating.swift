import CircuiteFoundation
import DesignDatabaseCore
import Foundation
import PhysicalDesignDatabaseRuntimeAdapter
import PhysicalDesignDatabaseSchema

public protocol OpenROADCanonicalDEFInteroperating: Sendable {
    func prepareImport(_ data: Data, sourceArtifact: ArtifactReference,
        dependencyContext: PhysicalDatabaseState, baseSnapshot: any DesignReadSnapshotReading,
        segmentID: DesignMutationPlanSegmentID, maximumDEFByteCount: UInt64) throws -> OpenROADCanonicalDEFPreparation
    func publish(_ preparation: OpenROADCanonicalDEFPreparation, operationID: DesignDatabaseOperationID,
        to handle: any DesignDatabaseHandle, readBudget: PhysicalDatabaseReadBudget) async throws -> OpenROADCanonicalDEFPublication
    func readCandidate(at revision: DesignRevisionReference, from handle: any DesignDatabaseHandle,
        budget: PhysicalDatabaseReadBudget) async throws -> PhysicalDatabaseState
}
