// swift-tools-version: 6.0

import PackageDescription

// The three layers of the app are separate modules, so the dependency rule of
// Clean Architecture is enforced by the compiler rather than by convention:
//
//     CountriesPresentation ──▶ CountriesDomain ◀── CountriesData
//
// `CountriesDomain` depends on nothing. Only the app target, acting as the
// composition root, knows all three.
let package = Package(
    name: "CountriesKit",
    platforms: [.iOS(.v17)],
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
            path: "Sources/Presentation"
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
