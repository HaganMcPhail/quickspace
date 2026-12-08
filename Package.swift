// swift-tools-version: 5.9
import PackageDescription

var products: [Product] = []
var targets: [Target] = [
    .target(name: "QuickspaceCore", resources: [.process("Resources")]),
    .testTarget(name: "QuickspaceCoreTests", dependencies: ["QuickspaceCore"])
]

#if os(macOS)
products.append(.executable(name: "Quickspace", targets: ["Quickspace"]))
targets.append(.executableTarget(name: "Quickspace", dependencies: ["QuickspaceCore"]))
#endif

let package = Package(
    name: "Quickspace",
    platforms: [.macOS("14.4")],
    products: products,
    targets: targets
)
