import Foundation
import DesignDatabaseCore

indirect enum EDACommandError: Error {
    case invalidArguments
    case invalidInput(String)
    case committedCandidateUnverified(receipt: DesignCommitReceipt, cause: any Error)
    case publicationRefused(String)
    case cleanupFailed(primary: (any Error)?, failures: [String])
}
