#!/bin/bash
# Build Gauge.app with the Command Line Tools and open it.
# GAUGE_PROFILE=1 signs it so Instruments can attach.
set -euo pipefail

cd "$(dirname "$0")/.."

swift build --package-path GaugeCore -c release
BIN="$(swift build --package-path GaugeCore -c release --show-bin-path)"

rm -rf build/Gauge.app
mkdir -p build/Gauge.app/Contents/MacOS

if [[ ! -f "$BIN/libGaugeCore.a" ]]; then
	echo "error: $BIN/libGaugeCore.a not found" >&2
	exit 1
fi

SDK="$(xcrun --show-sdk-path)"

# `import GaugeCore` needs the clang module SwiftPM generated for SMCBridge.
map="$(find GaugeCore/.build -name 'SMCBridge.modulemap' -type f -print -quit)"
if [[ -z "$map" ]]; then
	echo "error: SMCBridge.modulemap not found under GaugeCore/.build" >&2
	exit 1
fi

# libGaugeCore.a sometimes already archives SMCBridge.o. Link the separate
# object or archive only when the static library does not define the C API.
link_args=("$BIN/libGaugeCore.a")
if ! nm "$BIN/libGaugeCore.a" | grep -q ' T _SMCBridgeOpen'; then
	smc=""
	if [[ -f "$BIN/libSMCBridge.a" ]]; then
		smc="$BIN/libSMCBridge.a"
	elif [[ -f "$BIN/SMCBridge.o" ]]; then
		smc="$BIN/SMCBridge.o"
	else
		smc="$(find GaugeCore/.build -type f \( -name 'libSMCBridge.a' -o -name 'SMCBridge.o' \) ! -path '*/Intermediates.noindex/*' -print -quit)"
	fi
	if [[ -z "$smc" ]]; then
		echo "error: SMCBridge archive or object not found under GaugeCore/.build" >&2
		exit 1
	fi
	link_args+=("$smc")
fi

# Same for IOReportBridge, which GaugeCore imports for CPU and GPU energy.
ioreport_map="$(find GaugeCore/.build -name 'IOReportBridge.modulemap' -type f -print -quit)"
if [[ -z "$ioreport_map" ]]; then
	echo "error: IOReportBridge.modulemap not found under GaugeCore/.build" >&2
	exit 1
fi

if ! nm "$BIN/libGaugeCore.a" | grep -q ' T _IOReportBridgeOpen'; then
	ioreport=""
	if [[ -f "$BIN/libIOReportBridge.a" ]]; then
		ioreport="$BIN/libIOReportBridge.a"
	elif [[ -f "$BIN/IOReportBridge.o" ]]; then
		ioreport="$BIN/IOReportBridge.o"
	else
		ioreport="$(find GaugeCore/.build -type f \( -name 'libIOReportBridge.a' -o -name 'IOReportBridge.o' \) ! -path '*/Intermediates.noindex/*' -print -quit)"
	fi
	if [[ -z "$ioreport" ]]; then
		echo "error: IOReportBridge archive or object not found under GaugeCore/.build" >&2
		exit 1
	fi
	link_args+=("$ioreport")
fi

sources=()
while IFS= read -r -d '' src; do
	sources+=("$src")
done < <(find Gauge -name '*.swift' -print0)

plugin_args=(
	-Xfrontend -load-plugin-library
	-Xfrontend /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/libObservationMacros.dylib
)

# SwiftUI property wrappers (@State and others) are macros. Command Line Tools
# do not ship libSwiftUIMacros.dylib; load it when a toolchain on disk has it.
swiftui_plugin=""
for dir in \
	"$(dirname "$(command -v swiftc)")/../lib/swift/host/plugins" \
	"$(xcode-select -p)/usr/lib/swift/host/plugins" \
	"$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins" \
	/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins
do
	if [[ -f "$dir/libSwiftUIMacros.dylib" ]]; then
		swiftui_plugin="$dir/libSwiftUIMacros.dylib"
		break
	fi
done
if [[ -n "$swiftui_plugin" ]]; then
	plugin_args+=(
		-Xfrontend -load-plugin-library
		-Xfrontend "$swiftui_plugin"
	)
fi

swiftc -parse-as-library -O \
	-sdk "$SDK" \
	-module-name Gauge \
	-I "$BIN" \
	-Xcc -fmodule-map-file="$map" \
	-Xcc -fmodule-map-file="$ioreport_map" \
	"${sources[@]}" \
	-o build/Gauge.app/Contents/MacOS/Gauge \
	"${link_args[@]}" \
	-framework SwiftUI \
	-framework AppKit \
	-framework ServiceManagement \
	-framework IOKit \
	-lIOReport \
	"${plugin_args[@]}"

cp scripts/Gauge-Info.plist build/Gauge.app/Contents/Info.plist
if [[ "${GAUGE_PROFILE:-0}" == 1 ]]; then
	codesign --force --sign - --entitlements scripts/Gauge-Profile.entitlements build/Gauge.app
else
	codesign --force --sign - build/Gauge.app
fi
open build/Gauge.app
