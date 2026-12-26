#!/usr/bin/env python3
from pathlib import Path
import sys
root=Path(sys.argv[1]); project=root/'Reference.xcodeproj'; project.mkdir()
# A tiny deterministic PBX project: one UIKit app, one UI XCTest target.
ids={name:f'{i:024X}' for i,name in enumerate(['project','group','products','appFile','testFile','appProduct','testProduct','appBuild','testBuild','appSources','testSources','appFramework','testFramework','appResources','testResources','appTarget','testTarget','dependency','proxy','projectConfigList','appConfigList','testConfigList','projectDebug','appDebug','testDebug'],1)}
def i(name):return ids[name]
objects=[]
def obj(name,body):objects.append(f'{i(name)} = {{ {body} }};')
def arr(*names):return '('+','.join(i(name) for name in names)+',)'
obj('appFile','isa=PBXFileReference; lastKnownFileType=sourcecode.swift; path=Reference.swift; sourceTree="<group>";')
obj('testFile','isa=PBXFileReference; lastKnownFileType=sourcecode.swift; path=ReferenceUITests.swift; sourceTree="<group>";')
obj('appProduct','isa=PBXFileReference; explicitFileType=wrapper.application; path=Reference.app; sourceTree=BUILT_PRODUCTS_DIR;')
obj('testProduct','isa=PBXFileReference; explicitFileType=wrapper.cfbundle; path=ReferenceUITests.xctest; sourceTree=BUILT_PRODUCTS_DIR;')
obj('appBuild',f'isa=PBXBuildFile; fileRef={i("appFile")};')
obj('testBuild',f'isa=PBXBuildFile; fileRef={i("testFile")};')
obj('group',f'isa=PBXGroup; children={arr("appFile","testFile","products")}; sourceTree="<group>";')
obj('products',f'isa=PBXGroup; children={arr("appProduct","testProduct")}; name=Products; sourceTree="<group>";')
for name,kind,files in [('appSources','PBXSourcesBuildPhase',arr('appBuild')),('testSources','PBXSourcesBuildPhase',arr('testBuild')),('appFramework','PBXFrameworksBuildPhase','()'),('testFramework','PBXFrameworksBuildPhase','()'),('appResources','PBXResourcesBuildPhase','()'),('testResources','PBXResourcesBuildPhase','()')]:
    obj(name,f'isa={kind}; buildActionMask=2147483647; files={files}; runOnlyForDeploymentPostprocessing=0;')
obj('proxy',f'isa=PBXContainerItemProxy; containerPortal={i("project")}; proxyType=1; remoteGlobalIDString={i("appTarget")}; remoteInfo=Reference;')
obj('dependency',f'isa=PBXTargetDependency; target={i("appTarget")}; targetProxy={i("proxy")};')
obj('appTarget',f'isa=PBXNativeTarget; name=Reference; productName=Reference; productType="com.apple.product-type.application"; productReference={i("appProduct")}; buildConfigurationList={i("appConfigList")}; buildPhases={arr("appSources","appFramework","appResources")}; buildRules=(); dependencies=();')
obj('testTarget',f'isa=PBXNativeTarget; name=ReferenceUITests; productName=ReferenceUITests; productType="com.apple.product-type.bundle.ui-testing"; productReference={i("testProduct")}; buildConfigurationList={i("testConfigList")}; buildPhases={arr("testSources","testFramework","testResources")}; buildRules=(); dependencies={arr("dependency")};')
# Standard Simulator ad-hoc signature, no Apple account or profile.
common='SDKROOT=iphoneos; IPHONEOS_DEPLOYMENT_TARGET=15.0; TARGETED_DEVICE_FAMILY=1; SWIFT_VERSION=5.0; DEBUG_INFORMATION_FORMAT=dwarf; CLANG_ENABLE_MODULES=YES; CODE_SIGN_STYLE=Manual; CODE_SIGN_IDENTITY="-"; DEVELOPMENT_TEAM=""; GENERATE_INFOPLIST_FILE=YES; MARKETING_VERSION=0.0.1; CURRENT_PROJECT_VERSION=1;'
for name,settings in [('projectDebug',common),('appDebug',common+' PRODUCT_BUNDLE_IDENTIFIER=org.ocfproject.qaReferencePicker; PRODUCT_NAME=Reference; INFOPLIST_KEY_CFBundleDisplayName="OCF QA Reference";'),('testDebug',common+' PRODUCT_BUNDLE_IDENTIFIER=org.ocfproject.qaReferencePicker.UITests; PRODUCT_NAME=ReferenceUITests; TEST_TARGET_NAME=Reference; LD_RUNPATH_SEARCH_PATHS="$(inherited) @executable_path/Frameworks @loader_path/Frameworks";')]:
    obj(name,f'isa=XCBuildConfiguration; name=Debug; buildSettings={{ {settings} }};')
for name,conf in [('projectConfigList','projectDebug'),('appConfigList','appDebug'),('testConfigList','testDebug')]:
    obj(name,f'isa=XCConfigurationList; buildConfigurations={arr(conf)}; defaultConfigurationIsVisible=0; defaultConfigurationName=Debug;')
obj('project',f'isa=PBXProject; attributes={{ LastSwiftUpdateCheck=2650; LastUpgradeCheck=2650; TargetAttributes={{ {i("appTarget")}={{CreatedOnToolsVersion=26.5;}}; {i("testTarget")}={{CreatedOnToolsVersion=26.5; TestTargetID={i("appTarget")};}}; }}; }}; buildConfigurationList={i("projectConfigList")}; compatibilityVersion="Xcode 14.0"; developmentRegion=en; knownRegions=(en,Base); hasScannedForEncodings=0; mainGroup={i("group")}; productRefGroup={i("products")}; projectDirPath=""; projectRoot=""; targets={arr("appTarget","testTarget")};')
(project/'project.pbxproj').write_text('// !$*UTF8*$!\n{archiveVersion=1; classes={}; objectVersion=56; objects={\n'+'\n'.join(objects)+f'\n}}; rootObject={i("project")};}}\n')
scheme_dir=project/'xcshareddata/xcschemes'; scheme_dir.mkdir(parents=True)
def ref(target,product):return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{i(target)}" BuildableName="{product}" BlueprintName="{"Reference" if target=="appTarget" else "ReferenceUITests"}" ReferencedContainer="container:Reference.xcodeproj"/>'
app=ref('appTarget','Reference.app'); test=ref('testTarget','ReferenceUITests.xctest')
(scheme_dir/'Reference.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2650" version="1.7"><BuildAction parallelizeBuildables="NO" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="YES">{app}</BuildActionEntry><BuildActionEntry buildForTesting="YES" buildForRunning="NO" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="YES">{test}</BuildActionEntry></BuildActionEntries></BuildAction><TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables><TestableReference skipped="NO">{test}</TestableReference></Testables></TestAction><LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable></LaunchAction></Scheme>\n''')
