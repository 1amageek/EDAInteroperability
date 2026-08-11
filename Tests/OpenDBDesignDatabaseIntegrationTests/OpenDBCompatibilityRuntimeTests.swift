import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import OpenDBDesignDatabaseRuntimeAdapter
import OpenDBDesignDatabaseSchema
import Testing

@Suite("OpenDB compatibility DesignDatabase runtime")
struct OpenDBCompatibilityRuntimeTests {
  @Test("scoped OID bindings publish only to an exact candidate revision")
  func exactCandidateRoundTrip() async throws {
    let registration = try DesignDatabaseRuntimeRegistrationBuilder().build(
      schemaVersion: Schema.Version(1, 0, 0),
      contributions: [
        try OpenDBDesignDatabaseRuntimeAdapter().contribution(),
      ]
    )
    let locator = try DesignDatabaseLocator(
      namespace: "tests",
      segments: ["opendb-compatibility"]
    )
    let databaseID = try DesignDatabaseID(high: 31, low: 32)
    let genesisRevisionID = DesignRevisionID(high: 0, low: 1)
    let subjectScopeID = try DesignAuthorizationSubjectScopeID(
      high: 33,
      low: 34
    )
    let createOperationID = try DesignDatabaseOperationID(
      rawValue: "create-opendb-compatibility"
    )
    let capabilities = try DesignCapabilitySet([])
    let canonicalCreate = try DesignDatabaseRuntimeGenesisRequest(
      locator: locator,
      databaseID: databaseID,
      genesisRevisionID: genesisRevisionID,
      authorizationSubjectScopeID: subjectScopeID,
      operationID: createOperationID,
      declaredFeatureCapabilities: capabilities,
      initialSchemaBundle: registration.designSchemaBundle,
      registrationDigest: registration.registrationDigest
    )
    let provider = DesignDatabaseRuntimeProvider(
      registration: registration,
      containerProvider: OpenDBCompatibilityTestContainerProvider(),
      authorizationSubjectScopeID: subjectScopeID,
      creationRequestedAuthorization: DesignDatabaseAuthorizationGrantSet([
        .read,
        .proposeCandidate,
        .inspectOwnOperationOutcome,
      ]),
      authorizer: OpenDBCompatibilityTestAuthorizer()
    )
    let handle = try await provider.create(
      DesignDatabaseCreateRequest(
        locator: locator,
        databaseID: databaseID,
        genesisRevisionID: genesisRevisionID,
        operationID: createOperationID,
        initialSchemaBundle: registration.designSchemaBundle,
        declaredFeatureCapabilities: capabilities,
        requestDigest: canonicalCreate.requestDigest
      )
    )
    let genesis = handle.genesisRevision
    let snapshot = try await handle.openSnapshot(at: genesis)
    let bindingSet = try OpenDBCompatibilitySchemaTests().makeBindingSet()
    let plan: DesignMutationPlan
    do {
      plan = try OpenDBCompatibilityMutationPlanCompiler().compile(
        bindingSet,
        segmentID: DesignMutationPlanSegmentID(rawValue: "opendb-oids"),
        databaseID: databaseID,
        baseRevision: genesis,
        designSchemaBundleDigest: snapshot.designSchemaBundleDigest,
        dependencyRootDigest: snapshot.dependencyRootDigest,
        semanticDependencyGraphDigest: snapshot.semanticDependencyGraphDigest,
        sourceEvidenceDigest: try digest("opendb-source-evidence")
      )
      _ = await snapshot.close()
    } catch {
      _ = await snapshot.close()
      throw error
    }
    let operationID = try DesignDatabaseOperationID(
      rawValue: "import-opendb-oids"
    )
    let submission = DesignCommitSubmission(
      operationID: operationID,
      plan: plan,
      requestDigest: try DesignMutationPlanDigest.request(
        operationID: operationID,
        planDigest: plan.planDigest,
        using: SHA256ContentDigester()
      )
    )
    let receipt: DesignCommitReceipt
    switch try await handle.submit(submission) {
    case .committed(let committed):
      receipt = committed
    case .rejected(let rejection):
      throw OpenDBCompatibilityRuntimeTestFailure(
        "Candidate rejected: \(rejection)"
      )
    case .outcomeUnknown:
      throw OpenDBCompatibilityRuntimeTestFailure(
        "The in-memory candidate outcome was unknown."
      )
    }
    let candidate = try await handle.openSnapshot(at: receipt.candidateRevision)
    let stored = try await OpenDBDesignDatabaseSnapshotReader().readBindings(
      from: candidate,
      budget: OpenDBCompatibilityReadBudget()
    )

    #expect(stored == bindingSet)
    #expect(try await handle.resolve(.named(.main)) == genesis)
    #expect(
      try await handle.commitStatus(
        operation: receipt.operation,
        requestDigest: submission.requestDigest
      ) == .committed(receipt)
    )
    #expect(await candidate.close() == .closed)
    #expect(await handle.close() == .closed)
    #expect(await provider.close() == .closed)
  }

  private func digest(_ value: String) throws -> ContentDigest {
    try OpenDBCompatibilityDigesting.sha256(Array(value.utf8))
  }
}

private struct OpenDBCompatibilityRuntimeTestFailure: Error {
  let message: String

  init(_ message: String) {
    self.message = message
  }
}
