// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WidgetData",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "WidgetData", targets: ["WidgetData"]),
    ],
    dependencies: [
        .package(path: "../WidgetUI"),
    ],
    targets: [
        .target(name: "WidgetData", dependencies: [.product(name: "WidgetModel", package: "WidgetUI")]),
        .testTarget(name: "WidgetDataTests", dependencies: ["WidgetData", .product(name: "WidgetModel", package: "WidgetUI")]),
    ]
)
