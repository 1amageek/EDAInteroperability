import DesignDatabaseCore
import OpenROADInteroperability
import PhysicalDesignDatabaseSchema

public struct OpenROADCanonicalDEFPreparation: Sendable {
    public let importedDEF: OpenROADDEFImport
    public let state: PhysicalDatabaseState
    public let plan: DesignMutationPlan

    init(importedDEF: OpenROADDEFImport, state: PhysicalDatabaseState, plan: DesignMutationPlan) {
        self.importedDEF = importedDEF
        self.state = state
        self.plan = plan
    }
}
