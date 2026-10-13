import CircuiteFoundation
import DesignDatabaseCore

public enum OpenROADCanonicalDEFError: Error, Sendable {
    case invalidByteBudget
    case byteBudgetExceeded(limit: UInt64, requested: UInt64)
    case sourceArtifactMismatch
    case dependencyRevisionMismatch
    case dependencyRootMismatch(DesignFacetID)
    case destinationDatabaseMismatch
    case publicationRejected(DesignCommitRejection)
    case publicationOutcomeUnknown(DesignCommitUnknown)
    case committedCandidateUnverified(receipt: DesignCommitReceipt, cause: any Error)
    case candidateStateUnavailable
    case candidateStateMismatch
    case candidateDependenciesInvalidated
}
