import CircuiteFoundation
import DesignDatabaseCore
import OpenDBDesignDatabaseSchema
import PhysicalDesignDatabaseSchema

/// Public CLI wire fixture; actual subprocess decoding verifies this contract.
struct EDACLIWireInput: Codable {
    let sqlitePath: String
    let locator: DesignDatabaseLocator
    let databaseID: DesignDatabaseID
    let subjectScopeID: DesignAuthorizationSubjectScopeID
    let revision: DesignRevisionReference
    let operationID: DesignDatabaseOperationID
    let segmentID: DesignMutationPlanSegmentID
    let maximumDEFByteCount: UInt64
    let maximumReadPageCount: Int
    let readPageFetchLimit: Int
    let maximumReadDocumentByteCount: Int
    let dependencyContext: PhysicalDatabaseState?
    let defPath: String?
    let bindingSet: OpenDBCompatibilityBindingSet?
}
