// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WidgetUI",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "WidgetModel", targets: ["WidgetModel"]),
        .library(name: "WidgetUI", targets: ["WidgetUI"]),
    ],
    targets: [
        .target(name: "WidgetModel"),
        .target(name: "WidgetUI", dependencies: ["WidgetModel"]),
        .testTarget(
            name: "WidgetModelTests",
            dependencies: ["WidgetModel"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(name: "WidgetUITests", dependencies: ["WidgetUI", "WidgetModel"]),
    ]
)
