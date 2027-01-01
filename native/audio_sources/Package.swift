// swift-tools-version: 5.9
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Official SDK source and official XCFramework dependency checksums are
// pinned by the exact upstream revision. No user share or audio in the build.
let package = Package(
    name: "OCFAppleAudioSources",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [
        .library(name:"OCFAppleSourceTransport", targets:["OCFAppleSourceTransport"]),
        .library(name:"OCFAppleSourceStorage", targets:["OCFAppleSourceStorage"])
    ],
    dependencies: [.package(url:"https://github.com/meganz/sdk.git", revision:"c9b4bb1648595a27a566f0854694332bca58dd78")],
    targets: [
        .target(name:"OCFAppleSourceTransport",
                dependencies:[.product(name:"MEGASdkCpp",package:"sdk")],
                path:".",
                exclude:["mega_folder_protocol_test.cpp","apple/AppleSourceBookmarkStore.swift","apple/SourceChannels.swift","apple/Tests","apple/Notices"],
                sources:["mega_folder_session.cpp","apple/SourceTransport.mm"],
                publicHeadersPath:"apple/include",
                linkerSettings:[.linkedFramework("Foundation"),.linkedFramework("AudioToolbox")]),
        .target(name:"OCFAppleSourceStorage",path:"apple",
                exclude:["include","SourceTransport.mm","SourceChannels.swift","Tests"],
                sources:["AppleSourceBookmarkStore.swift"],resources:[.copy("Notices")]),
        .testTarget(name:"OCFAppleSourceTests",dependencies:["OCFAppleSourceTransport","OCFAppleSourceStorage"],
                    path:"apple/Tests")
    ],
    cxxLanguageStandard:.cxx17
)
