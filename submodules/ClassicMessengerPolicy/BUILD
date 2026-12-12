load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library", "swift_test")

swift_library(
    name = "ClassicMessengerPolicy",
    module_name = "ClassicMessengerPolicy",
    srcs = glob([
        "Sources/**/*.swift",
    ]),
    copts = [
        "-warnings-as-errors",
    ],
    visibility = [
        "//visibility:public",
    ],
)

# Host (macOS) test: the module needs nothing but Foundation.
# Run with `./build-input/bazel-*-darwin-arm64 test //submodules/ClassicMessengerPolicy:ClassicMessengerPolicyTests`.
swift_test(
    name = "ClassicMessengerPolicyTests",
    srcs = [
        "Tests/ClassicMessengerPolicyTests/ClassicMessengerPolicyTests.swift",
    ],
    copts = [
        "-warnings-as-errors",
    ],
    deps = [
        ":ClassicMessengerPolicy",
    ],
)
