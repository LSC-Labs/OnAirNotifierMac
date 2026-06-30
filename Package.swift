// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OnAirNotifierMac",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "OnAirNotifierMac", targets: ["OnAirNotifierMac"])
    ],
    targets: [
        .executableTarget(
            name: "OnAirNotifierMac",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreMediaIO"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("UserNotifications")
            ]
        )
    ]
)
