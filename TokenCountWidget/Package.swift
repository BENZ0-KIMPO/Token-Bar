// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TokenCountWidget",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "TokenCountWidget",
            targets: ["TokenCountWidget"]
        )
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "TokenCountWidget",
            dependencies: [],
            path: "Sources",
            resources: [
                .process("../Info.plist", "Info.plist")
            ],
            settings: [
                .define("SWIFT_PACKAGE"),
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__LINKEDIT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "$(SRCROOT)/Info.plist"
                ])
            ]
        )
    ]
)