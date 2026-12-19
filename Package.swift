// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "ReadingAssistant.HTMLToMarkdown",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "ReadingAssistant.HTMLToMarkdown",
            targets: ["ReadingAssistant_HTMLToMarkdown"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/scinfu/SwiftSoup.git", from: "2.6.0"),
        .package(url: "https://github.com/swiftlang/swift-markdown.git", from: "0.6.0"),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "ReadingAssistant_HTMLToMarkdown",
            dependencies: [
                .product(name: "SwiftSoup", package: "SwiftSoup"),
                .product(name: "Markdown", package: "swift-markdown"),
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
        .testTarget(
            name: "ReadingAssistant_HTMLToMarkdownTests",
            dependencies: [
                "ReadingAssistant_HTMLToMarkdown",
                .product(name: "SwiftSoup", package: "SwiftSoup"),
            ],
            resources: [
                .copy("list_with_anchor_image.html"),
                .copy("nested_lists.html"),
                .copy("dt_dd_html_element.html"),
                .copy("inline_list_item.html"),
                .copy("div_text.html"),
                .copy("list_with_p_without_dots.html"),
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
    ]
)
