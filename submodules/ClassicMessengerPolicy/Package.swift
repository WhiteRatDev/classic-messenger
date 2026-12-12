// swift-tools-version:5.9
// A standalone SwiftPM package so the policy tests run with `swift test` in CI, before the
// (much slower) Bazel build. Bazel builds the same sources through ./BUILD.
import PackageDescription

let package = Package(
    name: "ClassicMessengerPolicy",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .library(name: "ClassicMessengerPolicy", targets: ["ClassicMessengerPolicy"])
    ],
    targets: [
        .target(
            name: "ClassicMessengerPolicy",
            path: "Sources/ClassicMessengerPolicy"
        ),
        .testTarget(
            name: "ClassicMessengerPolicyTests",
            dependencies: ["ClassicMessengerPolicy"],
            path: "Tests/ClassicMessengerPolicyTests"
        )
    ]
)
