// swift-tools-version: 5.9
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Artifact is generated per real platform from the pinned official SDK and
// vcpkg public dependencies by prepare-mega-apple-package.sh before resolution.
let package = Package(
    name:"OCFAppleAudioSources",
    platforms:[.iOS(.v15),.macOS(.v12)],
    products:[
        .library(name:"OCFAppleSourceTransport",targets:["OCFAppleSourceTransport","OCFAppleSourceLinkage"]),
        .library(name:"OCFAppleSourceStorage",targets:["OCFAppleSourceStorage"])
    ],
    targets:[
        .binaryTarget(name:"OCFAppleSourceTransport",path:"staged-mega-sdk/OCFAppleSourceTransport.xcframework"),
        .target(name:"OCFAppleSourceLinkage",dependencies:["OCFAppleSourceTransport"],path:"apple/Linkage",linkerSettings:[
            .linkedLibrary("c++"),.linkedLibrary("z"),.linkedLibrary("bz2"),.linkedLibrary("iconv"),.linkedLibrary("resolv"),.linkedLibrary("sqlite3"),.linkedLibrary("compression"),.linkedLibrary("xml2"),.linkedLibrary("dl"),
            .linkedFramework("Foundation"),.linkedFramework("CoreFoundation"),.linkedFramework("Security"),.linkedFramework("AudioToolbox"),.linkedFramework("SystemConfiguration"),
            .linkedFramework("UIKit",.when(platforms:[.iOS])),.linkedFramework("AVFoundation",.when(platforms:[.iOS])),.linkedFramework("CoreGraphics",.when(platforms:[.iOS])),.linkedFramework("CoreImage",.when(platforms:[.iOS])),.linkedFramework("ImageIO",.when(platforms:[.iOS])),.linkedFramework("QuickLookThumbnailing",.when(platforms:[.iOS])),.linkedFramework("UniformTypeIdentifiers",.when(platforms:[.iOS])),
            .linkedFramework("Cocoa",.when(platforms:[.macOS])),.linkedFramework("CoreServices",.when(platforms:[.macOS])),.linkedFramework("DiskArbitration",.when(platforms:[.macOS]))
        ]),
        .target(name:"OCFAppleSourceStorage",path:"apple",exclude:["include","SourceTransport.mm","SourceChannels.swift","Tests","Linkage"],sources:["AppleSourceBookmarkStore.swift"],resources:[.copy("Notices"),.copy("GeneratedSDKNotices")]),
        .testTarget(name:"OCFAppleSourceTests",dependencies:["OCFAppleSourceLinkage","OCFAppleSourceStorage"],path:"apple/Tests")
    ]
)
