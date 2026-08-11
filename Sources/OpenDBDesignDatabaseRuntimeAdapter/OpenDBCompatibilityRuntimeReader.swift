import CircuiteFoundation
import Database
import DatabaseTypesFoundation
import DesignDatabaseRuntime
import Foundation
import OpenDBDesignDatabaseSchema

public struct OpenDBCompatibilityRuntimeReader: Sendable {
  public init() {}

  public func read(
    expectedRoot: ContentDigest,
    from reads: DesignDatabaseRuntimeReadSnapshot,
    budget: OpenDBCompatibilityReadBudget
  ) async throws -> OpenDBCompatibilityBindingSet {
    var partition = DirectoryPath<OpenDBCompatibilityFacetPage>()
    partition.set(
      OpenDBCompatibilityFacetPage.fields.facetID,
      to: OpenDBCompatibilityFacet.identityBinding.rawValue
    )
    partition.set(
      OpenDBCompatibilityFacetPage.fields.documentDigest,
      to: expectedRoot.hexadecimalValue
    )
    var pages: [OpenDBCompatibilityFacetPage] = []
    pages.reserveCapacity(min(budget.maximumPageCount, budget.pageFetchLimit))
    var continuation: DatabaseScanContinuation?
    repeat {
      let page = try await reads.scan(
        OpenDBCompatibilityFacetPage.self,
        in: partition,
        after: continuation,
        limit: budget.pageFetchLimit
      )
      pages.append(contentsOf: page.items)
      guard pages.count <= budget.maximumPageCount else {
        throw OpenDBCompatibilityReadError.pageBudgetExceeded(
          limit: budget.maximumPageCount
        )
      }
      continuation = page.continuation
    } while continuation != nil
    return try decode(
      pages: pages,
      expectedRoot: expectedRoot,
      budget: budget
    )
  }

  private func decode(
    pages: [OpenDBCompatibilityFacetPage],
    expectedRoot: ContentDigest,
    budget: OpenDBCompatibilityReadBudget
  ) throws -> OpenDBCompatibilityBindingSet {
    let ordered = pages.sorted { $0.ordinal < $1.ordinal }
    guard let first = ordered.first else {
      throw OpenDBCompatibilityReadError.invalidStoredPage(
        reason: "The compatibility facet has no materialized pages."
      )
    }
    guard first.pageCount == UInt64(ordered.count),
          first.documentByteCount <= budget.maximumDocumentByteCount,
          ordered.allSatisfy({ page in
            page.facetID == OpenDBCompatibilityFacet.identityBinding.rawValue
              && page.sourceScopeDigest == first.sourceScopeDigest
              && page.pageCount == first.pageCount
              && page.documentByteCount == first.documentByteCount
              && page.documentDigest == first.documentDigest
          }) else {
      if first.documentByteCount > budget.maximumDocumentByteCount {
        throw OpenDBCompatibilityReadError.byteBudgetExceeded(
          limit: budget.maximumDocumentByteCount,
          requested: first.documentByteCount
        )
      }
      throw OpenDBCompatibilityReadError.invalidStoredPage(
        reason: "The compatibility page metadata is inconsistent."
      )
    }
    for (index, page) in ordered.enumerated() {
      guard page.ordinal == UInt64(index) else {
        throw OpenDBCompatibilityReadError.invalidStoredPage(
          reason: "The compatibility pages are not contiguous."
        )
      }
    }
    guard let capacity = Int(exactly: first.documentByteCount) else {
      throw OpenDBCompatibilityReadError.byteBudgetExceeded(
        limit: budget.maximumDocumentByteCount,
        requested: first.documentByteCount
      )
    }
    var data = Data()
    data.reserveCapacity(capacity)
    for page in ordered {
      page.payload.withUnsafeBytes { bytes in
        data.append(bytes.bindMemory(to: UInt8.self))
      }
    }
    guard let actualByteCount = UInt64(exactly: data.count),
          actualByteCount == first.documentByteCount else {
      throw OpenDBCompatibilityReadError.invalidStoredPage(
        reason: "The materialized byte count does not match the page metadata."
      )
    }
    let actualRoot = try OpenDBCompatibilityDigesting.sha256(Array(data))
    guard actualRoot == expectedRoot,
          first.documentDigest == expectedRoot.hexadecimalValue else {
      throw OpenDBCompatibilityReadError.digestMismatch
    }
    let bindingSet: OpenDBCompatibilityBindingSet
    do {
      bindingSet = try OpenDBCompatibilityCanonicalCodec.decode(data)
    } catch {
      throw OpenDBCompatibilityReadError.invalidStoredPage(
        reason: String(describing: error)
      )
    }
    guard bindingSet.sourceScopeDigest.hexadecimalValue
            == first.sourceScopeDigest else {
      throw OpenDBCompatibilityReadError.invalidStoredPage(
        reason: "The source scope does not match the canonical document."
      )
    }
    return bindingSet
  }
}
