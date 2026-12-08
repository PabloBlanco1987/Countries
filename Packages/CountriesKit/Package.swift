// swift-tools-version: 6.0

import PackageDescription

// The three layers of the app are separate modules, so the dependency rule of
// Clean Architecture is declared in this manifest and checked by the build,
// rather than kept by convention:
//
//     CountriesPresentation ──▶ CountriesDomain ◀── CountriesData
//
// `CountriesDomain` depends on nothing. Only the app target, acting as the
// composition root, knows all three.
//
// A clean build fails on an import that breaks the rule. An incremental build
// may only warn, because the module of the other layer is already built.
let package = Package(
    name: "CountriesKit",
    // The language the texts of the app are written in.
    defaultLocalization: "en",
    // The oldest iOS the tests have been run on.
    platforms: [.iOS("18.6")],
    products: [
        .library(
            name: "CountriesKit",
            targets: ["CountriesDomain", "CountriesData", "CountriesPresentation"]
        ),
    ],
    targets: [
        .target(
            name: "CountriesDomain",
            path: "Sources/Domain"
        ),
        .target(
            name: "CountriesData",
            dependencies: ["CountriesDomain"],
            path: "Sources/Data"
        ),
        .target(
            name: "CountriesPresentation",
            dependencies: ["CountriesDomain"],
            path: "Sources/Presentation",
            // The String Catalog with the texts of the screens. Having a
            // resource is also what gives the module a bundle of its own,
            // `Bundle.module`, for its views to look their texts up in.
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "CountriesDomainTests",
            dependencies: ["CountriesDomain"],
            path: "Tests/DomainTests"
        ),
        .testTarget(
            name: "CountriesDataTests",
            dependencies: ["CountriesData"],
            path: "Tests/DataTests",
            // Answers recorded from the API. They are copied as they are, and
            // not processed, because a recording is only worth what it has of
            // literal.
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "CountriesPresentationTests",
            dependencies: ["CountriesPresentation"],
            path: "Tests/PresentationTests"
        ),
    ]
)
