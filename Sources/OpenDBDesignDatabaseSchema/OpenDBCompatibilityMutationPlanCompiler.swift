import CircuiteFoundation
import CircuiteFoundationCrypto
import DesignDatabaseCore

public struct OpenDBCompatibilityMutationPlanCompiler: Sendable {
  public init() {}

  public func compile(
    _ bindingSet: OpenDBCompatibilityBindingSet,
    segmentID: DesignMutationPlanSegmentID,
    databaseID: DesignDatabaseID,
    baseRevision: DesignRevisionReference,
    designSchemaBundleDigest: ContentDigest,
    dependencyRootDigest: ContentDigest,
    semanticDependencyGraphDigest: ContentDigest,
    sourceEvidenceDigest: ContentDigest
  ) throws -> DesignMutationPlan {
    let canonicalData = try OpenDBCompatibilityCanonicalCodec.encode(bindingSet)
    let payload = Array(canonicalData)
    let digester = SHA256ContentDigester()
    let payloadDigest = try DesignMutationPlanDigest.payload(
      payload,
      using: digester
    )
    let writeCount = try OpenDBCompatibilityCanonicalDocument.pageCount(
      forByteCount: canonicalData.count
    )
    let segment = try DesignMutationPlanSegment(
      id: segmentID,
      schemaID: try OpenDBDesignDatabaseSchema.schemaID,
      schemaVersion: .v1,
      adapterVersion: OpenDBDesignDatabaseSchema.adapterVersion,
      targetFacet: try OpenDBCompatibilityFacet.identityBinding.designFacetID,
      payload: payload,
      payloadDigest: payloadDigest,
      expectedWriteCount: writeCount
    )
    let budget = try DesignMutationPlanBudget(
      maximumSegmentCount: 1,
      maximumPayloadByteCount: UInt64(canonicalData.count),
      maximumPreparedWriteCount: writeCount,
      maximumValidationReadCount: 1
    )
    let planDigest = try DesignMutationPlanDigest.plan(
      databaseID: databaseID,
      baseRevision: baseRevision,
      designSchemaBundleDigest: designSchemaBundleDigest,
      dependencyRootDigest: dependencyRootDigest,
      semanticDependencyGraphDigest: semanticDependencyGraphDigest,
      sourceEvidenceDigest: sourceEvidenceDigest,
      budget: budget,
      segments: [segment],
      using: digester
    )
    return DesignMutationPlan(
      databaseID: databaseID,
      baseRevision: baseRevision,
      designSchemaBundleDigest: designSchemaBundleDigest,
      dependencyRootDigest: dependencyRootDigest,
      semanticDependencyGraphDigest: semanticDependencyGraphDigest,
      sourceEvidenceDigest: sourceEvidenceDigest,
      budget: budget,
      segments: [segment],
      planDigest: planDigest
    )
  }
}
