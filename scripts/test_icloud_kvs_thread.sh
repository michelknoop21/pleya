#!/usr/bin/env bash
# Runs the real iOS and macOS ICloudKvsPlugin.swift against a stub Flutter
# module and checks that the iCloud account is never looked up on the main
# thread. Needs only the macOS toolchain: no simulator, account or network.
# Then proves the check works: a copy that asks on the main thread must fail.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
check=scripts/icloud_kvs_thread_check
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT

# <plugin source> <Flutter module name> <binary> [swiftc flags for the stub]
build() {
  local source="$1" module="$2" binary="$3"
  shift 3
  mkdir -p "$out/$module"
  swiftc "$@" -parse-as-library -emit-library -static -emit-module -module-name "$module" \
    -emit-module-path "$out/$module/$module.swiftmodule" -o "$out/$module/lib$module.a" "$check/FlutterStub.swift"
  swiftc -parse-as-library -module-name ICloudKvsThreadCheck -I "$out/$module" -L "$out/$module" "-l$module" \
    -o "$out/$binary" "$source" "$check/ThreadCheck.swift"
}

build ios/Runner/ICloudKvsPlugin.swift Flutter ios
build macos/Runner/ICloudKvsPlugin.swift FlutterMacOS macos -D MESSENGER_PROPERTY
for binary in ios macos; do
  echo "== $binary"
  "$out/$binary"
done

echo "== negative control: asked on the main thread"
sed 's/Self\.identityQueue\.async {/do {/' ios/Runner/ICloudKvsPlugin.swift > "$out/OnMain.swift"
if cmp -s ios/Runner/ICloudKvsPlugin.swift "$out/OnMain.swift"; then
  echo "FAIL: the negative control changed nothing" >&2
  exit 1
fi
build "$out/OnMain.swift" Flutter on_main
if verdict="$("$out/on_main")"; then
  echo "FAIL: the check accepts a lookup on the main thread" >&2
  exit 1
fi
echo "$verdict"
[[ "$verdict" == "FAIL: the iCloud account was looked up on the main thread" ]]
