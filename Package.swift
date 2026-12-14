// swift-tools-version: 6.4
import PackageDescription

let package = Package(
  name: "EDAInteroperability",
  platforms: [.macOS("27.0")],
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
    .library(
      name: "OpenROADDesignDatabaseInteroperability",
      targets: ["OpenROADDesignDatabaseInteroperability"]
    ),
    .executable(name: "eda-interoperability", targets: ["EDAInteroperabilityCLI"]),
  ],
  dependencies: [
    .package(url: "https://github.com/1amageek/CircuiteFoundation.git", exact: "26.1021.1"),
    .package(url: "https://github.com/1amageek/LogicDesign.git", revision: "9fbffcb1dfbf37517dfc05aa0f37f53c6a5e7659"),
    .package(url: "https://github.com/1amageek/DesignDatabase.git", revision: "de202c729d1a1eb2d3aa6a3e2bbe1a12913eb058"),
    .package(url: "https://github.com/1amageek/PhysicalDesignEngine.git", revision: "8d5cdf22a858be1aa29605cc5aede9f3a11557ab"),
    .package(url: "https://github.com/1amageek/SignoffToolSupport.git", revision: "e15ea6cd60ca1957297aafbba839e51a478d735e"),
    .package(url: "https://github.com/1amageek/LogicDesignDatabaseIntegration.git", revision: "9f7afbb6f9287719835b1143bae76bbc08ab5cfb"),
    .package(url: "https://github.com/1amageek/PhysicalDesignDatabaseIntegration.git", revision: "df621b7f97b79b3e760a1f2da50aa206ec83a605"),
    .package(url: "https://github.com/1amageek/PDKDesignDatabaseIntegration.git", revision: "5bfff8fda45461137b591fe5246c3f77519493aa"),
    .package(url: "https://github.com/1amageek/StandardCellLibraryDesignDatabaseIntegration.git", revision: "3c39853255ee5ce0eff31f4181d38df6f1c2ee89"),
    .package(url: "https://github.com/1amageek/PDKKit.git", revision: "82fddd548af704b3f0723eada8e5b09df2dad6e4"),
    .package(
      url: "https://github.com/1amageek/database-kit.git",
      exact: "26.0809.4"
    ),
    .package(
      url: "https://github.com/1amageek/database-types.git",
      exact: "26.0730.0"
    ),
    // Resolve the framework namespace API without importing StorageKit.
    .package(url: "https://github.com/1amageek/storage-kit.git", exact: "26.0807.0"),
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
        .product(name: "LogicDesignSerialization", package: "LogicDesign"),
      ],
      exclude: ["DESIGN.md"]
    ),
    .target(
      name: "OpenDBInteroperability",
      dependencies: [
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
      ],
      exclude: ["DESIGN.md", "Mapping/DESIGN.md"]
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
      ],
      exclude: ["DESIGN.md"]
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
      ],
      exclude: ["DESIGN.md"]
    ),
    .target(
      name: "OpenROADInteroperability",
      dependencies: [
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
        .product(name: "PhysicalDesignCore", package: "PhysicalDesignEngine"),
      ],
      exclude: ["DESIGN.md", "DEFMapping/DESIGN.md"]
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
      ],
      exclude: ["DESIGN.md", "ProcessExecution/DESIGN.md"]
    ),
    .target(
      name: "OpenROADDesignDatabaseInteroperability",
      dependencies: [
        "OpenROADInteroperability",
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationFoundation", package: "CircuiteFoundation"),
        .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
        .product(name: "DesignDatabaseRuntime", package: "DesignDatabase"),
        .product(name: "PhysicalDesignDatabaseSchema", package: "PhysicalDesignDatabaseIntegration"),
        .product(name: "PhysicalDesignDatabaseRuntimeAdapter", package: "PhysicalDesignDatabaseIntegration"),
      ],
      exclude: ["DESIGN.md", "CanonicalDEF/DESIGN.md"]
    ),
    .executableTarget(
      name: "EDAInteroperabilityCLI",
      dependencies: [
        "XLSInteroperability",
        "OpenDBDesignDatabaseSchema",
        "OpenDBDesignDatabaseRuntimeAdapter",
        "OpenROADProcessInteroperability",
        "OpenROADDesignDatabaseInteroperability",
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationFoundation", package: "CircuiteFoundation"),
        .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
        .product(name: "DesignDatabaseRuntime", package: "DesignDatabase"),
        .product(name: "Database", package: "database-framework"),
        .product(name: "LogicDesignDatabaseRuntimeAdapter", package: "LogicDesignDatabaseIntegration"),
        .product(name: "PDKDesignDatabaseRuntimeAdapter", package: "PDKDesignDatabaseIntegration"),
        .product(name: "StandardCellLibraryDesignDatabaseRuntimeAdapter", package: "StandardCellLibraryDesignDatabaseIntegration"),
        .product(name: "PhysicalDesignDatabaseSchema", package: "PhysicalDesignDatabaseIntegration"),
        .product(name: "PhysicalDesignDatabaseRuntimeAdapter", package: "PhysicalDesignDatabaseIntegration"),
        .product(name: "SignoffToolSupport", package: "SignoffToolSupport"),
      ],
      exclude: ["DESIGN.md", "DatabaseCommands/DESIGN.md"]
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
    .testTarget(
      name: "OpenROADDesignDatabaseInteroperabilityTests",
      dependencies: [
        "OpenROADDesignDatabaseInteroperability",
        "OpenROADInteroperability",
        "OpenROADProcessInteroperability",
        "OpenDBDesignDatabaseSchema",
        "OpenDBDesignDatabaseRuntimeAdapter",
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
        .product(name: "CircuiteFoundationFoundation", package: "CircuiteFoundation"),
        .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
        .product(name: "DesignDatabaseRuntime", package: "DesignDatabase"),
        .product(name: "Database", package: "database-framework"),
        .product(name: "LogicDesignDatabaseSchema", package: "LogicDesignDatabaseIntegration"),
        .product(name: "LogicDesignDatabaseRuntimeAdapter", package: "LogicDesignDatabaseIntegration"),
        .product(name: "PDKDesignDatabaseSchema", package: "PDKDesignDatabaseIntegration"),
        .product(name: "PDKDesignDatabaseRuntimeAdapter", package: "PDKDesignDatabaseIntegration"),
        .product(name: "StandardCellLibraryDesignDatabaseSchema", package: "StandardCellLibraryDesignDatabaseIntegration"),
        .product(name: "StandardCellLibraryDesignDatabaseRuntimeAdapter", package: "StandardCellLibraryDesignDatabaseIntegration"),
        .product(name: "PhysicalDesignDatabaseSchema", package: "PhysicalDesignDatabaseIntegration"),
        .product(name: "PhysicalDesignDatabaseRuntimeAdapter", package: "PhysicalDesignDatabaseIntegration"),
        .product(name: "LogicIR", package: "LogicDesign"),
        .product(name: "PDKCore", package: "PDKKit"),
        .product(name: "PDKStandardViews", package: "PDKKit"),
        .product(name: "PhysicalDesignCore", package: "PhysicalDesignEngine"),
        .product(name: "SignoffToolSupport", package: "SignoffToolSupport"),
      ]
    ),
  ]
)
