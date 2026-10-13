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
    .package(url: "https://github.com/1amageek/CircuiteFoundation.git", revision: "c952ac5ebe3c21bf0cbd6d6ac239130efd732b3a"),
    .package(url: "https://github.com/1amageek/LogicDesign.git", revision: "1a19e56b48860e291e6f9ac5d0abbbfd9ee40562"),
    .package(url: "https://github.com/1amageek/DesignDatabase.git", revision: "711d92a028689b983d082ca5030608e6caa81650"),
    .package(url: "https://github.com/1amageek/PhysicalDesignEngine.git", revision: "83d4e6737c8fa2da843468224705e971997d42fd"),
    .package(url: "https://github.com/1amageek/SignoffToolSupport.git", revision: "9cca85eb46bdec65d5c054d43a9f00a892490160"),
    .package(url: "https://github.com/1amageek/LogicDesignDatabaseIntegration.git", revision: "e622a0ab0ff1a3603b3d5b876f70b6e5666442c7"),
    .package(url: "https://github.com/1amageek/PhysicalDesignDatabaseIntegration.git", revision: "d6d2b1c12bcf0c8b20eb2398a743e592313b6af7"),
    .package(url: "https://github.com/1amageek/PDKDesignDatabaseIntegration.git", revision: "70c8390910007c1e37df9167f402faddb457d95a"),
    .package(url: "https://github.com/1amageek/StandardCellLibraryDesignDatabaseIntegration.git", revision: "7f3757738200674dfff3db4138d019441bf64be6"),
    .package(url: "https://github.com/1amageek/PDKKit.git", revision: "9dc4d40931e7c9f8172fa09353fe2f3abe5c0233"),
    .package(
      url: "https://github.com/1amageek/database-kit.git",
      exact: "26.0809.4"
    ),
    .package(
      url: "https://github.com/1amageek/database-types.git",
      exact: "26.0730.0"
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
