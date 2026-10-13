import Foundation

struct EDAProcessCommandInput: Codable {
    let executablePath: String
    let technologyLEFPath: String
    let libraryLEFPaths: [String]
    let inputDEFPath: String
    let outputDirectoryPath: String
    let runIdentifier: String
    let environment: [String: String]?
    let maximumOutputByteCount: UInt64
    let maximumOutputDEFByteCount: UInt64
    let timeoutSeconds: Double
    let cleanupTimeoutSeconds: Double
}
