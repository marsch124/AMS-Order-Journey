// swift-tools-version: 5.9
// The rules of AMS Order Journey: what an order, a thing, a return and a follow-up are (with PackTrack's field names),
// when something is late, how a second mail folds in, how the PackTrack history comes across and how two copies of
// the file become one. No screens here, so `swift test --package-path Core` runs anywhere in seconds.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented values.
import PackageDescription

let package = Package(
    name: "JourneyCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "JourneyCore", targets: ["JourneyCore"])],
    targets: [
        .target(name: "JourneyCore"),
        .testTarget(name: "JourneyCoreTests", dependencies: ["JourneyCore"]),
    ]
)
