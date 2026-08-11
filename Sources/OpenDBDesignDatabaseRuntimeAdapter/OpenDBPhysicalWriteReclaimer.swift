import Database
import DesignDatabaseRuntime
import OpenDBDesignDatabaseSchema

extension OpenDBDesignDatabaseRuntimeAdapter:
  DesignDatabaseRuntimePhysicalWriteReclaimer
{
  static let physicalStorageType =
    "OpenDBDesignDatabaseSchema.OpenDBCompatibilityFacetPage.v1"

  public var storageType: String { Self.physicalStorageType }

  public func deleteImmutableWrite(
    _ identity: DesignDatabaseRuntimeImmutableWriteIdentity,
    from transaction: any DatabaseTransactionWriting
  ) async throws(DesignDatabaseRuntimePhysicalWriteReclaimerError) {
    let components = try DesignDatabaseRuntimePhysicalWriteDeletion
      .requirePartitionComponents(identity, storageType: storageType, count: 2)
    var partition = DirectoryPath<OpenDBCompatibilityFacetPage>()
    partition.set(OpenDBCompatibilityFacetPage.fields.facetID, to: components[0])
    partition.set(
      OpenDBCompatibilityFacetPage.fields.documentDigest,
      to: components[1]
    )
    try await DesignDatabaseRuntimePhysicalWriteDeletion.delete(
      identity,
      model: OpenDBCompatibilityFacetPage.self,
      identifiedBy: identity.modelID,
      in: partition,
      expectedIdentity: Self.physicalWriteIdentity,
      from: transaction
    )
  }

  static func physicalWriteIdentity(
    _ page: OpenDBCompatibilityFacetPage
  ) throws(DesignDatabaseRuntimePreparedMutationError)
    -> DesignDatabaseRuntimeImmutableWriteIdentity
  {
    try DesignDatabaseRuntimeImmutableWriteIdentity(
      storageType: physicalStorageType,
      partitionComponents: [page.facetID, page.documentDigest],
      modelID: page.id
    )
  }
}
