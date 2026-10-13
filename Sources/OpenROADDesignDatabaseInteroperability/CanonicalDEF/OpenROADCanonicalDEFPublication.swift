import DesignDatabaseCore
import PhysicalDesignDatabaseSchema

public struct OpenROADCanonicalDEFPublication: Sendable {
    public let receipt: DesignCommitReceipt
    public let state: PhysicalDatabaseState

    init(receipt: DesignCommitReceipt, state: PhysicalDatabaseState) {
        self.receipt = receipt
        self.state = state
    }
}
