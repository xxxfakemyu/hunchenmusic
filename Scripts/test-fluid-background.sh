#!/bin/bash
# Host-only checks of production artwork shader, appearance and beat envelopes.
set -euo pipefail
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HARNESS_ROOT="$(mktemp -d /tmp/hunchen-background-tests.XXXXXX)"
trap 'rm -rf "$HARNESS_ROOT"' EXIT
mkdir -p "$HARNESS_ROOT/Sources/HunChenCore" "$HARNESS_ROOT/Tests/HunChenCoreTests"
cat > "$HARNESS_ROOT/Package.swift" <<'PACKAGE'
// swift-tools-version: 6.1
import PackageDescription
let package = Package(name: "HunChenBackgroundChecks", platforms: [.macOS(.v15)], targets: [
    .target(name: "HunChenCore", swiftSettings: [.swiftLanguageMode(.v5)]),
    .testTarget(name: "HunChenCoreTests", dependencies: ["HunChenCore"], swiftSettings: [.swiftLanguageMode(.v5)])
])
PACKAGE
for source in \
    Sources/HunChen/Core/PlatformCompatibility.swift \
    Sources/HunChen/Core/MainWindowVisibility.swift \
    Sources/HunChen/Core/Player/AudioSpectrum.swift \
    Sources/HunChen/DesignSystem/ArtworkPalette.swift \
    Sources/HunChen/Features/Player/NowPlayingFluidBackground.swift; do
    cp "$PROJECT_ROOT/$source" "$HARNESS_ROOT/Sources/HunChenCore/"
done
cp "$PROJECT_ROOT/Tests/HunChenCoreTests/FluidBackgroundTests.swift" "$HARNESS_ROOT/Tests/HunChenCoreTests/"
swift test --package-path "$HARNESS_ROOT"
