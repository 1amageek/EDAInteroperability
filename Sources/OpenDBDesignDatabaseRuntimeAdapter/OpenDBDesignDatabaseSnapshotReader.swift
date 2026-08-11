import DesignDatabaseCore
import DesignDatabaseRuntime
import OpenDBDesignDatabaseSchema

public struct OpenDBDesignDatabaseSnapshotReader: Sendable {
  public init() {}

  public func readBindings(
    from snapshot: any DesignReadSnapshot,
    budget: OpenDBCompatibilityReadBudget
  ) async throws -> OpenDBCompatibilityBindingSet? {
    let facetID = try OpenDBCompatibilityFacet.identityBinding.designFacetID
    guard let expectedRoot = snapshot.facetRoots.first(where: {
      $0.facetID == facetID
    })?.digest else {
      return nil
    }
    guard let runtimeSnapshot = snapshot as? DesignDatabaseRuntimeSnapshot else {
      throw OpenDBCompatibilityReadError.snapshotImplementationUnavailable
    }
    return try await runtimeSnapshot.withRuntimeReads(
      maximumReadCount: try budget.runtimeReadCount
    ) { reads in
      try await OpenDBCompatibilityRuntimeReader().read(
        expectedRoot: expectedRoot,
        from: reads,
        budget: budget
      )
    }
  }
}
