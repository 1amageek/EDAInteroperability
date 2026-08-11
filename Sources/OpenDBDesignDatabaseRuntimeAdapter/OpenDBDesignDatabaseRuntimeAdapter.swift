import CircuiteFoundation
import CircuiteFoundationCrypto
import Database
import DesignDatabaseCore
import DesignDatabaseRuntime
import Foundation
import OpenDBDesignDatabaseSchema

public struct OpenDBDesignDatabaseRuntimeAdapter:
  DesignDatabaseRuntimeMutationAdapter,
  Sendable
{
  public let schemaID: DesignSchemaID
  public let schemaVersion = SchemaVersion.v1
  public let adapterVersion = OpenDBDesignDatabaseSchema.adapterVersion
  public let supportedFacets: Set<DesignFacetID>

  public init() throws {
    schemaID = try OpenDBDesignDatabaseSchema.schemaID
    supportedFacets = [
      try OpenDBCompatibilityFacet.identityBinding.designFacetID,
    ]
  }

  public func contribution() throws -> DesignDatabaseRuntimeContribution {
    let bindingDigest = try OpenDBCompatibilityDigesting.sha256(
      Array(OpenDBDesignDatabaseSchema.bindingManifest.utf8)
    )
    return try DesignDatabaseRuntimeContribution(
      id: DesignDatabaseRuntimeContributionID(
        "lsi.interoperability.opendb"
      ),
      designSchemaMember: DesignSchemaBundleMember(
        schemaID: schemaID,
        version: schemaVersion,
        canonicalDigest: bindingDigest
      ),
      bindingDigest: bindingDigest,
      entities: [try OpenDBCompatibilityFacetPage.schemaEntity],
      entityRuntimes: [
        try DatabaseFrameworkRuntime.entity(
          OpenDBCompatibilityFacetPage.self
        ),
      ],
      mutationAdapter: self,
      physicalWriteReclaimers: [self]
    )
  }

  public func validate(
    _ segment: DesignMutationPlanSegment,
    in context: DesignDatabaseRuntimeMutationValidation
  ) async throws(DesignDatabaseRuntimeMutationAdapterError)
    -> DesignDatabaseRuntimeValidatedMutation {
    guard segment.schemaID == schemaID,
          segment.schemaVersion == schemaVersion,
          segment.adapterVersion == adapterVersion,
          segment.targetFacet == supportedFacets.first else {
      throw .invalidPayload(
        reason: "The OpenDB compatibility segment binding is not registered."
      )
    }
    let bindingSet: OpenDBCompatibilityBindingSet
    do {
      bindingSet = try OpenDBCompatibilityCanonicalCodec.decode(
        Data(segment.payload)
      )
    } catch {
      throw .invalidPayload(reason: String(describing: error))
    }
    let document: OpenDBCompatibilityCanonicalDocument
    do {
      document = try OpenDBCompatibilityCanonicalDocument(
        bindingSet: bindingSet
      )
    } catch {
      throw .invalidPayload(reason: String(describing: error))
    }
    guard document.pages.count == segment.expectedWriteCount else {
      throw .invalidPayload(
        reason: "The declared write count does not match the canonical page count."
      )
    }
    let observedPayloadDigest: ContentDigest
    do {
      observedPayloadDigest = try DesignMutationPlanDigest.payload(
        segment.payload,
        using: SHA256ContentDigester()
      )
    } catch {
      throw .invalidPayload(reason: String(describing: error))
    }
    guard observedPayloadDigest == segment.payloadDigest,
          document.facetRootDigest == segment.payloadDigest else {
      throw .invalidPayload(
        reason: "The canonical OpenDB binding payload digest does not match the segment."
      )
    }
    _ = context
    let capsuleData: Data
    do {
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
      capsuleData = try encoder.encode(
        OpenDBValidatedMutationCapsule(
          canonicalData: Array(document.canonicalData),
          sourceScopeDigest: bindingSet.sourceScopeDigest
        )
      )
    } catch {
      throw .invalidPayload(
        reason: "The validated OpenDB capsule could not be encoded: \(error)"
      )
    }
    return DesignDatabaseRuntimeValidatedMutation(
      segmentID: segment.id,
      materializationPayload: Array(capsuleData)
    )
  }

  public func materializeValidatedMutation(
    _ validation: DesignDatabaseRuntimeValidatedMutationRecord,
    for segment: DesignMutationPlanSegment,
    in context: DesignDatabaseRuntimeMutationRestoration
  ) throws(DesignDatabaseRuntimeMutationAdapterError)
    -> any DesignDatabaseRuntimePreparedMutation {
    _ = context
    do {
      let capsule = try JSONDecoder().decode(
        OpenDBValidatedMutationCapsule.self,
        from: Data(validation.materializationPayload)
      )
      let materialization = try OpenDBCompatibilityCanonicalDocument
        .materializeValidated(
          canonicalData: Data(capsule.canonicalData),
          sourceScopeDigest: capsule.sourceScopeDigest
        )
      guard UInt64(materialization.pages.count) == segment.expectedWriteCount,
            materialization.facetRootDigest == segment.payloadDigest else {
        throw DesignDatabaseRuntimeMutationAdapterError.invalidPayload(
          reason: "The materialized OpenDB pages do not match the validated segment."
        )
      }
      return OpenDBCompatibilityPreparedMutation(
        segmentID: validation.segmentID,
        pages: materialization.pages,
        facetRootDigest: materialization.facetRootDigest,
        changeContributionDigest: materialization.facetRootDigest
      )
    } catch let error as DesignDatabaseRuntimeMutationAdapterError {
      throw error
    } catch {
      throw .invalidPayload(
        reason: "The validated OpenDB input could not be materialized: \(error)"
      )
    }
  }
}
