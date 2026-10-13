import CircuiteFoundation
import DesignDatabaseCore

struct EDATestAuthorizer: DesignDatabaseAuthorizing {
    func authorizeRequestedGrants(_ requested: DesignDatabaseAuthorizationGrantSet,
        for subjectScopeID: DesignAuthorizationSubjectScopeID) async throws(DesignDatabaseError) -> DesignDatabaseAuthorizationGrantSet { requested }
    func authorize(_ grant: DesignDatabaseAuthorizationGrant,
        for subjectScopeID: DesignAuthorizationSubjectScopeID) async throws(DesignDatabaseError) {}
}
