import CircuiteFoundation
import DesignDatabaseCore

struct EDALocalOperatorAuthorizer: DesignDatabaseAuthorizing {
    let subjectScopeID: DesignAuthorizationSubjectScopeID
    static let allowed = DesignDatabaseAuthorizationGrantSet([.read, .proposeCandidate, .inspectOwnOperationOutcome])

    func authorizeRequestedGrants(_ requested: DesignDatabaseAuthorizationGrantSet,
        for subjectScopeID: DesignAuthorizationSubjectScopeID) async throws(DesignDatabaseError) -> DesignDatabaseAuthorizationGrantSet {
        for grant in requested.grants { try await authorize(grant, for: subjectScopeID) }
        return requested
    }
    func authorize(_ grant: DesignDatabaseAuthorizationGrant,
        for subjectScopeID: DesignAuthorizationSubjectScopeID) async throws(DesignDatabaseError) {
        guard subjectScopeID == self.subjectScopeID, Self.allowed.contains(grant) else {
            throw .unauthorized(grant: grant, subjectScopeID: subjectScopeID)
        }
    }
}
