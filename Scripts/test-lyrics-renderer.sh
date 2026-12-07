#!/bin/bash
# Host-only tests of the actual typography/timing sources, independent of
# unrelated application test targets. Never invokes iOS automation.
set -euo pipefail
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HARNESS_ROOT="$(mktemp -d /tmp/hunchen-lyrics-tests.XXXXXX)"
trap 'rm -rf "$HARNESS_ROOT"' EXIT
mkdir -p "$HARNESS_ROOT/Sources/HunChenCore" "$HARNESS_ROOT/Tests/HunChenCoreTests"
cat > "$HARNESS_ROOT/Package.swift" <<'PACKAGE'
// swift-tools-version: 6.1
import PackageDescription
let package = Package(name: "HunChenLyricsChecks", platforms: [.macOS(.v15)], targets: [
    .target(name: "HunChenCore", swiftSettings: [.swiftLanguageMode(.v5)]),
    .testTarget(name: "HunChenCoreTests", dependencies: ["HunChenCore"], swiftSettings: [.swiftLanguageMode(.v5)])
])
PACKAGE
for source in \
    Sources/HunChen/Core/PlatformCompatibility.swift \
    Sources/HunChen/DesignSystem/RubyText.swift \
    Sources/HunChen/Features/Player/KaraokeGlyphRenderer.swift \
    Sources/HunChen/Core/Player/Lyrics/LyricModels.swift \
    Sources/HunChen/Core/Player/Lyrics/LyricTimingTextAttribute.swift \
    Sources/HunChen/Core/Player/Lyrics/TimedLyricTextBuilder.swift \
    Sources/HunChen/Core/Player/Lyrics/LyricWordSegmenter.swift \
    Sources/HunChen/Core/Player/Lyrics/LyricLongToneEmphasis.swift \
    Sources/HunChen/Core/Player/Lyrics/LyricHighlightRevealProgress.swift; do
    cp "$PROJECT_ROOT/$source" "$HARNESS_ROOT/Sources/HunChenCore/"
done
# Use the production model declarations without the API/parser dependencies.
python3 - "$PROJECT_ROOT" "$HARNESS_ROOT" <<'PY'
import pathlib, sys
root, harness = map(pathlib.Path, sys.argv[1:])
models = (root / 'Sources/HunChen/Core/Models/LyricsParser.swift').read_text().split('struct ParsedLyrics:')[0]
ruby = (root / 'Sources/HunChen/Core/Models/Furigana/RubyAligner.swift').read_text().split('/// Splits a word')[0]
(harness / 'Sources/HunChenCore/Models.swift').write_text(models + '\n' + ruby)
PY
cp "$PROJECT_ROOT/Tests/HunChenCoreTests/KaraokeGlyphVisualStateTests.swift" "$HARNESS_ROOT/Tests/HunChenCoreTests/"
cp "$PROJECT_ROOT/Tests/HunChenCoreTests/KaraokeGlyphRendererTests.swift" "$HARNESS_ROOT/Tests/HunChenCoreTests/"
swift test --package-path "$HARNESS_ROOT"
