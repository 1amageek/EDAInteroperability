import Database
import DesignDatabaseCore
import DesignDatabaseRuntime

struct EDATestSQLiteProvider: DesignDatabaseRuntimeContainerProviding {
    let path: String
    func openContainer(for locator: DesignDatabaseLocator,
        registration: DesignDatabaseRuntimeRegistrationBundle) async throws(DesignDatabaseRuntimeError) -> DBContainer {
        do {
            return try await DBContainer.sqlite(for: registration.schema, path: path,
                monotonicClock: EDATestMonotonicClock(), wallClock: EDATestWallClock(),
                runtimeConfiguration: registration.runtimeConfiguration, security: .disabled)
        } catch { throw .containerProviderFailed(reason: String(describing: error)) }
    }
}
