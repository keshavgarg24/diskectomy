#!/usr/bin/env python3
"""Writes xcode/Diskectomy.xcodeproj, a thin Xcode project around the app sources.

The Swift package stays the source of truth. The project exists because only Xcode's build extracts the App Intents
metadata that Siri and Shortcuts need. scripts/build-app.sh builds the app with it. Run this again after adding or
removing a file under Sources/Diskectomy.
"""
import hashlib, os, pathlib

root = pathlib.Path(__file__).resolve().parent.parent
sources = sorted(p.relative_to(root) for p in (root / "Sources/Diskectomy").rglob("*.swift"))
resources = [pathlib.Path("packaging/AppIcon.icns"), pathlib.Path("LICENSE")]

def uid(name: str) -> str:
    return hashlib.md5(name.encode()).hexdigest()[:24].upper()

objs = {}
def add(key, body): objs[uid(key)] = body
def ref(key): return uid(key)

group_children = []
build_sources, build_resources = [], []
for p in sources:
    k = f"file:{p}"
    add(k, f'isa = PBXFileReference; lastKnownFileType = sourcecode.swift; name = "{p.name}"; path = "../{p}"; sourceTree = "<group>";')
    add(f"build:{p}", f"isa = PBXBuildFile; fileRef = {ref(k)};")
    group_children.append(ref(k)); build_sources.append(ref(f"build:{p}"))
for p in resources:
    k = f"file:{p}"
    kind = "image.icns" if p.suffix == ".icns" else "text"
    add(k, f'isa = PBXFileReference; lastKnownFileType = {kind}; name = "{p.name}"; path = "../{p}"; sourceTree = "<group>";')
    add(f"build:{p}", f"isa = PBXBuildFile; fileRef = {ref(k)};")
    group_children.append(ref(k)); build_resources.append(ref(f"build:{p}"))
plist = pathlib.Path("packaging/Info.plist")
add("file:plist", f'isa = PBXFileReference; lastKnownFileType = text.plist.xml; name = "Info.plist"; path = "../{plist}"; sourceTree = "<group>";')
group_children.append(ref("file:plist"))
add("product", 'isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Diskectomy.app; sourceTree = BUILT_PRODUCTS_DIR;')

add("pkgref", 'isa = XCLocalSwiftPackageReference; relativePath = "..";')
add("pkgdep", f'isa = XCSwiftPackageProductDependency; productName = DiskectomyCore;')
add("build:pkg", f'isa = PBXBuildFile; productRef = {ref("pkgdep")};')

add("phase:src", f'isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = ({", ".join(build_sources)}); runOnlyForDeploymentPostprocessing = 0;')
add("phase:fw", f'isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = ({ref("build:pkg")}); runOnlyForDeploymentPostprocessing = 0;')
add("phase:res", f'isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = ({", ".join(build_resources)}); runOnlyForDeploymentPostprocessing = 0;')

add("group:main", f'isa = PBXGroup; children = ({", ".join(group_children)}, {ref("group:products")}); sourceTree = "<group>";')
add("group:products", f'isa = PBXGroup; children = ({ref("product")}); name = Products; sourceTree = "<group>";')

common = 'SWIFT_VERSION = 5.0; MACOSX_DEPLOYMENT_TARGET = 13.0; SDKROOT = macosx; CLANG_ENABLE_MODULES = YES;'
add("cfg:proj:debug", f'isa = XCBuildConfiguration; buildSettings = {{ {common} ONLY_ACTIVE_ARCH = YES; SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG; }}; name = Debug;')
add("cfg:proj:release", f'isa = XCBuildConfiguration; buildSettings = {{ {common} ONLY_ACTIVE_ARCH = NO; SWIFT_COMPILATION_MODE = wholemodule; SWIFT_OPTIMIZATION_LEVEL = "-O"; }}; name = Release;')
tgt = ('PRODUCT_BUNDLE_IDENTIFIER = com.keshavgarg.diskectomy; PRODUCT_NAME = Diskectomy; INFOPLIST_FILE = ../packaging/Info.plist; '
       'GENERATE_INFOPLIST_FILE = NO; CODE_SIGN_IDENTITY = "-"; CODE_SIGN_STYLE = Manual; CODE_SIGNING_REQUIRED = NO; '
       'ENABLE_HARDENED_RUNTIME = NO; ENABLE_USER_SCRIPT_SANDBOXING = NO; COMBINE_HIDPI_IMAGES = YES; '
       'LD_RUNPATH_SEARCH_PATHS = "@executable_path/../Frameworks"; OTHER_LDFLAGS = "-weak_framework FoundationModels"; '
       'ASSETCATALOG_COMPILER_APPICON_NAME = ""; ENABLE_APP_INTENTS_METADATA_GENERATION = YES;')
add("cfg:tgt:debug", f'isa = XCBuildConfiguration; buildSettings = {{ {tgt} }}; name = Debug;')
add("cfg:tgt:release", f'isa = XCBuildConfiguration; buildSettings = {{ {tgt} }}; name = Release;')
add("list:proj", f'isa = XCConfigurationList; buildConfigurations = ({ref("cfg:proj:debug")}, {ref("cfg:proj:release")}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
add("list:tgt", f'isa = XCConfigurationList; buildConfigurations = ({ref("cfg:tgt:debug")}, {ref("cfg:tgt:release")}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
add("target", f'isa = PBXNativeTarget; buildConfigurationList = {ref("list:tgt")}; buildPhases = ({ref("phase:src")}, {ref("phase:fw")}, {ref("phase:res")}); buildRules = (); dependencies = (); name = DiskectomyApp; packageProductDependencies = ({ref("pkgdep")}); productName = DiskectomyApp; productReference = {ref("product")}; productType = "com.apple.product-type.application";')
add("project", f'isa = PBXProject; attributes = {{ BuildIndependentTargetsInParallel = 1; LastSwiftUpdateCheck = 1600; LastUpgradeCheck = 1600; }}; buildConfigurationList = {ref("list:proj")}; compatibilityVersion = "Xcode 14.0"; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base); mainGroup = {ref("group:main")}; packageReferences = ({ref("pkgref")}); productRefGroup = {ref("group:products")}; projectDirPath = ""; projectRoot = ""; targets = ({ref("target")});')

out = ["// !$*UTF8*$!", "{", "\tarchiveVersion = 1;", "\tclasses = {", "\t};", "\tobjectVersion = 60;", "\tobjects = {"]
for k in sorted(objs): out.append(f"\t\t{k} = {{{objs[k]}}};")
out += ["\t};", f"\trootObject = {ref('project')};", "}"]
dest = root / "xcode/Diskectomy.xcodeproj"
dest.mkdir(parents=True, exist_ok=True)
(dest / "project.pbxproj").write_text("\n".join(out) + "\n")
print("wrote", dest / "project.pbxproj", f"({len(sources)} sources)")
