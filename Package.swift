// swift-tools-version: 6.3
import PackageDescription
import Foundation

let workspaceRoot = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent()
  .deletingLastPathComponent()
let isLSIWorkspace = FileManager.default.fileExists(
  atPath: workspaceRoot.appendingPathComponent("docs/workspace-packages.json").path
)

func workspaceDependency(named name: String, revision: String) -> Package.Dependency {
  let siblingManifest = workspaceRoot.appendingPathComponent(name).appendingPathComponent("Package.swift")
  if isLSIWorkspace, FileManager.default.fileExists(atPath: siblingManifest.path) {
    return .package(path: "../\(name)")
  }
  return .package(
    url: "https://github.com/1amageek/\(name).git",
    revision: revision
  )
}

let package = Package(
  name: "EDAInteroperability",
  platforms: [.macOS(.v26)],
  products: [
    .library(name: "XLSInteroperability", targets: ["XLSInteroperability"]),
    .library(name: "OpenDBInteroperability", targets: ["OpenDBInteroperability"]),
    .library(
      name: "OpenDBDesignDatabaseSchema",
      targets: ["OpenDBDesignDatabaseSchema"]
    ),
    .library(
      name: "OpenDBDesignDatabaseRuntimeAdapter",
      targets: ["OpenDBDesignDatabaseRuntimeAdapter"]
    ),
    .library(name: "OpenROADInteroperability", targets: ["OpenROADInteroperability"]),
    .library(
      name: "OpenROADProcessInteroperability",
      targets: ["OpenROADProcessInteroperability"]
    ),
  ],
  dependencies: [
    workspaceDependency(
      named: "CircuiteFoundation",
      revision: "1dd75ecf2b8758c54c4e008ff5fd59e263cce0e6"
    ),
    workspaceDependency(
      named: "LogicDesign",
      revision: "1ad3b929412e9d459be45a7cb3a426d99aa9417b"
    ),
    workspaceDependency(
      named: "DesignDatabase",
      revision: "747275e3d40f3dffa050e703c7207ae18b237a63"
    ),
    workspaceDependency(
      named: "PhysicalDesignEngine",
      revision: "a3befb76dc3c5053a9636ccb8c0e8989a060dd98"
    ),
    workspaceDependency(
      named: "SignoffToolSupport",
      revision: "2c36104106bdfc8c279629c162c3ced9d7401328"
    ),
    .package(
      url: "https://github.com/1amageek/database-kit.git",
      exact: "26.0809.4"
    ),
    .package(
      url: "https://github.com/1amageek/database-types.git",
      from: "26.0730.0"
    ),
    .package(
      url: "https://github.com/1amageek/database-framework.git",
      exact: "26.0809.1",
      traits: ["SQLite"]
    ),
  ],
  targets: [
    .target(
      name: "XLSInteroperability",
      dependencies: [
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(
          name: "CircuiteFoundationFoundation",
          package: "CircuiteFoundation"
        ),
        .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
        .product(name: "LogicIR", package: "LogicDesign"),
      ]
    ),
    .target(
      name: "OpenDBInteroperability",
      dependencies: [
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
      ]
    ),
    .target(
      name: "OpenDBDesignDatabaseSchema",
      dependencies: [
        "OpenDBInteroperability",
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
        .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
        .product(name: "DatabaseKit", package: "database-kit"),
        .product(name: "DatabaseTypes", package: "database-types"),
        .product(name: "DatabaseTypesFoundation", package: "database-types"),
      ]
    ),
    .target(
      name: "OpenDBDesignDatabaseRuntimeAdapter",
      dependencies: [
        "OpenDBDesignDatabaseSchema",
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
        .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
        .product(name: "DesignDatabaseRuntime", package: "DesignDatabase"),
        .product(name: "Database", package: "database-framework"),
      ]
    ),
    .target(
      name: "OpenROADInteroperability",
      dependencies: [
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
        .product(name: "PhysicalDesignCore", package: "PhysicalDesignEngine"),
      ]
    ),
    .target(
      name: "OpenROADProcessInteroperability",
      dependencies: [
        "OpenROADInteroperability",
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationFoundation", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationFileSystem", package: "CircuiteFoundation"),
        .product(name: "SignoffToolSupport", package: "SignoffToolSupport"),
      ]
    ),
    .testTarget(
      name: "XLSInteroperabilityTests",
      dependencies: ["XLSInteroperability"]
    ),
    .testTarget(
      name: "OpenDBInteroperabilityTests",
      dependencies: [
        "OpenDBInteroperability",
        .product(name: "DesignDatabaseNative", package: "DesignDatabase"),
      ]
    ),
    .testTarget(
      name: "OpenDBDesignDatabaseIntegrationTests",
      dependencies: [
        "OpenDBDesignDatabaseSchema",
        "OpenDBDesignDatabaseRuntimeAdapter",
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
        .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
        .product(name: "DesignDatabaseRuntime", package: "DesignDatabase"),
        .product(name: "Database", package: "database-framework"),
      ]
    ),
    .testTarget(
      name: "OpenROADInteroperabilityTests",
      dependencies: ["OpenROADInteroperability"]
    ),
    .testTarget(
      name: "OpenROADProcessInteroperabilityTests",
      dependencies: [
        "OpenROADProcessInteroperability",
        .product(name: "SignoffToolSupport", package: "SignoffToolSupport"),
      ]
    ),
  ]
)
