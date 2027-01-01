// swift-tools-version: 5.9
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Official SDK source and dependency checksums are verified by
// packaging/audio-sources/prepare-mega-apple-package.sh before Xcode resolves.
// The sole supported build option change disables experimental uploads.
let package = Package(
    name: "OCFAppleAudioSources",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [
        .library(name:"OCFAppleSourceTransport", targets:["OCFAppleSourceTransport"]),
        .library(name:"OCFAppleSourceStorage", targets:["OCFAppleSourceStorage"])
    ],
    dependencies: [.package(path:"staged-mega-sdk")],
    targets: [
        .target(name:"OCFAppleSourceTransport",
                dependencies:[.product(name:"MEGASdkCpp",package:"staged-mega-sdk")],
                path:".",
                exclude:["staged-mega-sdk","mega_folder_protocol_test.cpp","apple/AppleSourceBookmarkStore.swift","apple/SourceChannels.swift","apple/Tests","apple/Notices"],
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
