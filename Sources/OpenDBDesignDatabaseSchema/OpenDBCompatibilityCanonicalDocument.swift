import CircuiteFoundation
import DatabaseTypes
import DatabaseTypesFoundation
import Foundation

public struct OpenDBCompatibilityCanonicalDocument: Sendable {
  public static let defaultPageByteCount = 64 * 1_024

  public let bindingSet: OpenDBCompatibilityBindingSet
  public let canonicalData: Data
  public let facetRootDigest: ContentDigest
  public let pages: [OpenDBCompatibilityFacetPage]

  public init(
    bindingSet: OpenDBCompatibilityBindingSet,
    pageByteCount: Int = Self.defaultPageByteCount
  ) throws(OpenDBDesignDatabaseSchemaError) {
    guard pageByteCount > 0 else {
      throw .invalidPageByteCount(pageByteCount)
    }
    let data = try OpenDBCompatibilityCanonicalCodec.encode(bindingSet)
    let digest: ContentDigest
    do {
      digest = try OpenDBCompatibilityDigesting.sha256(Array(data))
    } catch {
      throw .encodingFailed(reason: String(describing: error))
    }
    let byteCount = data.count
    let pageCount = max(1, (byteCount + pageByteCount - 1) / pageByteCount)
    guard let persistedPageCount = UInt64(exactly: pageCount),
          let persistedByteCount = UInt64(exactly: byteCount) else {
      throw .pageCountOverflow
    }
    let owner = ByteString(retaining: data)
    var pages: [OpenDBCompatibilityFacetPage] = []
    pages.reserveCapacity(pageCount)
    for index in 0..<pageCount {
      let lower = index * pageByteCount
      let upper = min(byteCount, lower + pageByteCount)
      guard let ordinal = UInt64(exactly: index) else {
        throw .pageCountOverflow
      }
      pages.append(
        OpenDBCompatibilityFacetPage(
          id: Self.pageID(ordinal),
          facetID: OpenDBCompatibilityFacet.identityBinding.rawValue,
          sourceScopeDigest: bindingSet.sourceScopeDigest.hexadecimalValue,
          ordinal: ordinal,
          pageCount: persistedPageCount,
          documentByteCount: persistedByteCount,
          documentDigest: digest.hexadecimalValue,
          payload: owner[lower..<upper]
        )
      )
    }
    self.bindingSet = bindingSet
    canonicalData = data
    facetRootDigest = digest
    self.pages = pages
  }

  public static func pageCount(
    forByteCount byteCount: Int,
    pageByteCount: Int = defaultPageByteCount
  ) throws(OpenDBDesignDatabaseSchemaError) -> UInt64 {
    guard pageByteCount > 0 else {
      throw .invalidPageByteCount(pageByteCount)
    }
    let count = max(1, (byteCount + pageByteCount - 1) / pageByteCount)
    guard let result = UInt64(exactly: count) else {
      throw .pageCountOverflow
    }
    return result
  }

  /// Materializes pages from a Runtime-authenticated validation capsule.
  /// This method intentionally does not repeat compatibility validation.
  public static func materializeValidated(
    canonicalData: Data,
    sourceScopeDigest: ContentDigest,
    pageByteCount: Int = defaultPageByteCount
  ) throws(OpenDBDesignDatabaseSchemaError) -> (
    facetRootDigest: ContentDigest,
    pages: [OpenDBCompatibilityFacetPage]
  ) {
    guard pageByteCount > 0 else {
      throw .invalidPageByteCount(pageByteCount)
    }
    let digest: ContentDigest
    do {
      digest = try OpenDBCompatibilityDigesting.sha256(Array(canonicalData))
    } catch {
      throw .encodingFailed(reason: String(describing: error))
    }
    let pageCount = max(
      1,
      (canonicalData.count + pageByteCount - 1) / pageByteCount
    )
    guard let persistedPageCount = UInt64(exactly: pageCount),
          let persistedByteCount = UInt64(exactly: canonicalData.count) else {
      throw .pageCountOverflow
    }
    let owner = ByteString(retaining: canonicalData)
    var pages: [OpenDBCompatibilityFacetPage] = []
    pages.reserveCapacity(pageCount)
    for index in 0..<pageCount {
      guard let ordinal = UInt64(exactly: index) else {
        throw .pageCountOverflow
      }
      let lower = index * pageByteCount
      let upper = min(canonicalData.count, lower + pageByteCount)
      pages.append(
        OpenDBCompatibilityFacetPage(
          id: pageID(ordinal),
          facetID: OpenDBCompatibilityFacet.identityBinding.rawValue,
          sourceScopeDigest: sourceScopeDigest.hexadecimalValue,
          ordinal: ordinal,
          pageCount: persistedPageCount,
          documentByteCount: persistedByteCount,
          documentDigest: digest.hexadecimalValue,
          payload: owner[lower..<upper]
        )
      )
    }
    return (digest, pages)
  }

  private static func pageID(_ ordinal: UInt64) -> String {
    let value = String(ordinal)
    return String(repeating: "0", count: 20 - value.count) + value
  }
}
