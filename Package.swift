// swift-tools-version: 6.3
import PackageDescription

let package = Package(
  name: "EDAInteroperability",
  platforms: [.macOS(.v26)],
  products: [
    .library(name: "XLSInteroperability", targets: ["XLSInteroperability"]),
    .library(name: "OpenDBInteroperability", targets: ["OpenDBInteroperability"]),
    .library(name: "OpenROADInteroperability", targets: ["OpenROADInteroperability"]),
    .library(
      name: "OpenROADProcessInteroperability",
      targets: ["OpenROADProcessInteroperability"]
    ),
  ],
  dependencies: [
    .package(path: "../CircuiteFoundation"),
    .package(path: "../LogicDesign"),
    .package(path: "../DesignDatabase"),
    .package(path: "../PhysicalDesignEngine"),
    .package(path: "../SignoffToolSupport"),
  ],
  targets: [
    .target(
      name: "XLSInteroperability",
      dependencies: [
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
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
      name: "OpenROADInteroperability",
      dependencies: [
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
        .product(name: "PhysicalDesignCore", package: "PhysicalDesignEngine"),
      ]
    ),
    .target(
      name: "OpenROADProcessInteroperability",
      dependencies: [
        "OpenROADInteroperability",
        .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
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
