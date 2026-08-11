import Foundation

public enum OpenDBCompatibilityCanonicalCodec {
  public static func encode(
    _ bindingSet: OpenDBCompatibilityBindingSet
  ) throws(OpenDBDesignDatabaseSchemaError) -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    do {
      return try encoder.encode(bindingSet)
    } catch {
      throw .encodingFailed(reason: String(describing: error))
    }
  }

  public static func decode(
    _ data: Data,
    requireCanonicalEncoding: Bool = true
  ) throws(OpenDBDesignDatabaseSchemaError) -> OpenDBCompatibilityBindingSet {
    let bindingSet: OpenDBCompatibilityBindingSet
    do {
      bindingSet = try JSONDecoder().decode(
        OpenDBCompatibilityBindingSet.self,
        from: data
      )
    } catch let error as OpenDBDesignDatabaseSchemaError {
      throw error
    } catch {
      throw .decodingFailed(reason: String(describing: error))
    }
    if requireCanonicalEncoding {
      let canonical = try encode(bindingSet)
      guard canonical == data else {
        throw .nonCanonicalPayload
      }
    }
    return bindingSet
  }
}
