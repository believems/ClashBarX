#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="${APP_NAME:-ClashBarX}"
BUNDLE_ID="${BUNDLE_ID:-com.clashbar}"
APP_VERSION="${APP_VERSION:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
TARGET_ARCH="${TARGET_ARCH:-}"
RELEASE_OPTIMIZE_FOR_SIZE="${RELEASE_OPTIMIZE_FOR_SIZE:-1}"
STRIP_BINARIES="${STRIP_BINARIES:-1}"
PREPROCESS_DIR="${PREPROCESS_DIR:-$ROOT/dist/preprocess}"
PREPROCESSED_ICON_PATH="${PREPROCESSED_ICON_PATH:-$PREPROCESS_DIR/${APP_NAME}.icns}"
PREPROCESSED_MIHOMO_PATH="${PREPROCESSED_MIHOMO_PATH:-$PREPROCESS_DIR/mihomo}"
REQUIRE_MIHOMO_BINARY="${REQUIRE_MIHOMO_BINARY:-1}"
BUNDLE_MIHOMO_BINARY="${BUNDLE_MIHOMO_BINARY:-1}"

APP="$ROOT/dist/${APP_NAME}.app"
HELPER_LABEL="com.clashbar.proxyhelper"
HELPER_PLIST_SOURCE="$ROOT/Sources/ProxyHelper/LaunchDaemons/${HELPER_LABEL}.plist"

cd "$ROOT"

# 件P P2：体积相关前端编译选项按工具链实测支持启用——发版 CI 的 Xcode 小版本不可控，
# 工具链不认识某选项时跳过并说明，避免发版构建失败。探测用最小源文件真实试编译。
# -enable-experimental-opaque-type-erasure 名称含 experimental：以行为为准采纳——
# 实测不改变 String(describing:)/Mirror 等可观测输出、release 全量测试全绿，且上游
# 发布构建已在使用；-enable-single-module-llvm-emission 是 WMO 单模块 IR 发射的
# 纯代码生成策略。两者均只为缩小产物体积。
SIZE_FRONTEND_OPTIONS=(
  -enable-single-module-llvm-emission
  -enable-experimental-opaque-type-erasure
)

probe_frontend_option() {
  local option="$1"
  local probe_dir
  probe_dir="$(mktemp -d "${TMPDIR:-/tmp}/${APP_NAME}.option-probe.XXXXXX")"
  printf 'let x = 1\n' > "$probe_dir/probe.swift"
  if swiftc -Xfrontend "$option" "$probe_dir/probe.swift" -o "$probe_dir/probe.bin" >/dev/null 2>&1; then
    rm -rf "$probe_dir"
    return 0
  fi
  rm -rf "$probe_dir"
  return 1
}

BUILD_ARGS=(-c release)
if [ "$RELEASE_OPTIMIZE_FOR_SIZE" = "1" ]; then
  BUILD_ARGS+=(-Xswiftc -Osize)
  for size_option in "${SIZE_FRONTEND_OPTIONS[@]}"; do
    if probe_frontend_option "$size_option"; then
      BUILD_ARGS+=(-Xswiftc -Xfrontend -Xswiftc "$size_option")
      echo "Size option enabled: $size_option"
    else
      echo "Skipping size option: $size_option (not supported by the current toolchain)"
    fi
  done
fi
if [ "$TARGET_ARCH" = "universal" ]; then
  BUILD_ARGS+=(--arch arm64 --arch x86_64)
elif [ -n "$TARGET_ARCH" ]; then
  BUILD_ARGS+=(--arch "$TARGET_ARCH")
fi
swift build "${BUILD_ARGS[@]}"

# 产物目录以编译器自报为准（--show-bin-path）：swift-build 新 backend 的目录结构
# 随版本/架构/交叉编译浮动（.build/release、.build/<arch>-apple-macosx/release、
# .build/out/Products/Release……），写死候选路径会在干净 CI 环境漏定位。
BUILD_PRODUCTS_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"
BIN_CANDIDATE="$BUILD_PRODUCTS_DIR/ClashBar"
RESOURCE_BUNDLE_CANDIDATE="$BUILD_PRODUCTS_DIR/ClashBar_ClashBar.bundle"
HELPER_BIN_CANDIDATE="$BUILD_PRODUCTS_DIR/ClashBarProxyHelper"
BIN_PATTERN="*/release/ClashBar"
RESOURCE_BUNDLE_PATTERN="*/release/ClashBar_ClashBar.bundle"
HELPER_PATTERN="*/release/ClashBarProxyHelper"

resolve_build_artifact() {
  local candidate="$1"
  local artifact_type="$2"
  local release_pattern="$3"

  if [ "$artifact_type" = "file" ] && [ -f "$candidate" ]; then
    echo "$candidate"
    return
  fi
  if [ "$artifact_type" = "dir" ] && [ -d "$candidate" ]; then
    echo "$candidate"
    return
  fi

  # Newer SwiftPM (swift-build backend) puts --arch builds under .build/release
  # (-> .build/out/Products/Release) instead of .build/<arch>-apple-macosx/release.
  local fallback
  fallback="$ROOT/.build/release/$(basename "$candidate")"
  if [ "$artifact_type" = "file" ] && [ -f "$fallback" ]; then
    echo "$fallback"
    return
  fi
  if [ "$artifact_type" = "dir" ] && [ -d "$fallback" ]; then
    echo "$fallback"
    return
  fi

  local find_type="f"
  if [ "$artifact_type" = "dir" ]; then
    find_type="d"
  fi
  find "$ROOT/.build" -path "$release_pattern" -type "$find_type" | head -n 1 || true
}

artifact_size_bytes() {
  stat -f%z "$1"
}

# 件P P3：目录体积按文件精确求和（字节），不依赖 du 的块大小口径。
directory_size_bytes() {
  find "$1" -type f -print0 | xargs -0 stat -f %z | awk '{s+=$1} END {print s}'
}

format_bytes() {
  local bytes="${1:-0}"
  awk -v bytes="$bytes" '
    BEGIN {
      split("B KiB MiB GiB TiB", units, " ")
      size = bytes + 0
      idx = 1
      while (size >= 1024 && idx < 5) {
        size /= 1024
        idx++
      }
      if (idx == 1) {
        printf "%d %s", size, units[idx]
      } else {
        printf "%.1f %s", size, units[idx]
      }
    }
  '
}

print_artifact_size() {
  local label="$1"
  local path="$2"
  local bytes
  bytes="$(artifact_size_bytes "$path")"
  echo "$label: $(format_bytes "$bytes") ($bytes bytes)"
}

strip_binary_if_enabled() {
  local label="$1"
  local path="$2"

  if [ "$STRIP_BINARIES" != "1" ]; then
    print_artifact_size "$label (strip disabled)" "$path"
    return
  fi

  if ! command -v strip >/dev/null 2>&1; then
    echo "strip command not found while STRIP_BINARIES=1." >&2
    exit 1
  fi

  local before_bytes
  local after_bytes
  before_bytes="$(artifact_size_bytes "$path")"
  strip -S -x "$path"
  after_bytes="$(artifact_size_bytes "$path")"
  echo "$label stripped: $(format_bytes "$before_bytes") -> $(format_bytes "$after_bytes")"
}

resolve_mihomo_install_path() {
  local filename="${1:-mihomo}"
  local bundle_dir="$APP/Contents/Resources/ClashBar_ClashBar.bundle"
  local resources_dir="$APP/Contents/Resources"
  # Newer SwiftPM builds the resource bundle with a Contents/Resources layout, and the app
  # resolves resources from the bundle's resourceURL, so prefer that directory when it exists.
  local candidates=(
    "$bundle_dir/Contents/Resources/$filename"
    "$bundle_dir/$filename"
    "$bundle_dir/bin/$filename"
    "$bundle_dir/Resources/bin/$filename"
    "$resources_dir/bin/$filename"
    "$resources_dir/Resources/bin/$filename"
    "$resources_dir/$filename"
  )
  local path=""

  for path in "${candidates[@]}"; do
    if [ -f "$path" ]; then
      echo "$path"
      return
    fi
  done

  for path in "${candidates[@]}"; do
    if [ -d "$(dirname "$path")" ]; then
      echo "$path"
      return
    fi
  done

  echo "$bundle_dir/$filename"
}

remove_bundled_mihomo_candidates() {
  local filename="$1"
  local path=""

  while IFS= read -r path; do
    [ -n "$path" ] || continue
    if [ -f "$path" ]; then
      rm -f "$path"
    fi
  done < <(printf '%s\n' \
    "$(resolve_mihomo_install_path "$filename")" \
    "$APP/Contents/Resources/ClashBar_ClashBar.bundle/bin/$filename" \
    "$APP/Contents/Resources/ClashBar_ClashBar.bundle/Resources/bin/$filename" \
    "$APP/Contents/Resources/bin/$filename" \
    "$APP/Contents/Resources/Resources/bin/$filename" \
    "$APP/Contents/Resources/$filename" | awk '!seen[$0]++')
}

BIN="$(resolve_build_artifact "$BIN_CANDIDATE" file "$BIN_PATTERN")"
RESOURCE_BUNDLE="$(resolve_build_artifact "$RESOURCE_BUNDLE_CANDIDATE" dir "$RESOURCE_BUNDLE_PATTERN")"
HELPER_BIN="$(resolve_build_artifact "$HELPER_BIN_CANDIDATE" file "$HELPER_PATTERN")"

if [ ! -f "$BIN" ]; then
  echo "Build output not found: $BIN" >&2
  exit 1
fi
if [ ! -d "$RESOURCE_BUNDLE" ]; then
  echo "Resource bundle not found: $RESOURCE_BUNDLE" >&2
  exit 1
fi
if [ ! -f "$HELPER_BIN" ]; then
  echo "Helper build output not found: $HELPER_BIN" >&2
  exit 1
fi
if [ "$TARGET_ARCH" = "universal" ]; then
  for built_binary in "$BIN" "$HELPER_BIN"; do
    local_archs="$(lipo -archs "$built_binary")"
    for wanted_arch in arm64 x86_64; do
      case " $local_archs " in
        *" $wanted_arch "*) ;;
        *)
          echo "Universal binary missing $wanted_arch: $built_binary ($local_archs)" >&2
          exit 1
          ;;
      esac
    done
  done
elif [ -n "$TARGET_ARCH" ]; then
  for built_binary in "$BIN" "$HELPER_BIN"; do
    if [ "$(lipo -archs "$built_binary")" != "$TARGET_ARCH" ]; then
      echo "Expected $TARGET_ARCH binary, got $(lipo -archs "$built_binary"): $built_binary" >&2
      exit 1
    fi
  done
fi
if [ ! -f "$HELPER_PLIST_SOURCE" ]; then
  echo "Helper plist not found: $HELPER_PLIST_SOURCE" >&2
  exit 1
fi

rm -rf "$APP"
mkdir -p \
  "$APP/Contents/MacOS" \
  "$APP/Contents/Resources" \
  "$APP/Contents/Library/HelperTools" \
  "$APP/Contents/Library/LaunchDaemons"

cp "$BIN" "$APP/Contents/MacOS/ClashBar"
chmod +x "$APP/Contents/MacOS/ClashBar"

rm -rf "$APP/Contents/Resources/ClashBar_ClashBar.bundle"
cp -R "$RESOURCE_BUNDLE" "$APP/Contents/Resources/ClashBar_ClashBar.bundle"

if [ "$BUNDLE_MIHOMO_BINARY" = "1" ]; then
  if [ -f "$PREPROCESSED_MIHOMO_PATH" ]; then
    MIHOMO_SOURCE_PATH="$PREPROCESSED_MIHOMO_PATH"
  elif [ -f "$(resolve_mihomo_install_path "mihomo")" ]; then
    MIHOMO_SOURCE_PATH="$(resolve_mihomo_install_path "mihomo")"
  else
    MIHOMO_SOURCE_PATH=""
  fi

  if [ -n "$MIHOMO_SOURCE_PATH" ]; then
    MIHOMO_INSTALL_PATH="$(resolve_mihomo_install_path "mihomo.gz")"
    mkdir -p "$(dirname "$MIHOMO_INSTALL_PATH")"
    remove_bundled_mihomo_candidates "mihomo"
    remove_bundled_mihomo_candidates "mihomo.gz"
    gzip -c "$MIHOMO_SOURCE_PATH" > "$MIHOMO_INSTALL_PATH"
    chmod 644 "$MIHOMO_INSTALL_PATH"
    echo "Bundled compressed mihomo payload: $MIHOMO_INSTALL_PATH"
  elif [ "$REQUIRE_MIHOMO_BINARY" = "1" ]; then
    echo "Missing preprocessed mihomo binary: $PREPROCESSED_MIHOMO_PATH" >&2
    echo "Run ./Scripts/preprocess.sh (or ./Scripts/build.sh app/all) before packaging." >&2
    exit 1
  else
    echo "Warning: preprocessed mihomo binary not found, and no bundled mihomo resource was available."
  fi
else
  remove_bundled_mihomo_candidates "mihomo"
  remove_bundled_mihomo_candidates "mihomo.gz"
  echo "Skipped bundling mihomo payload."
fi

cp "$HELPER_BIN" "$APP/Contents/Library/HelperTools/$HELPER_LABEL"
chmod +x "$APP/Contents/Library/HelperTools/$HELPER_LABEL"
cp "$HELPER_PLIST_SOURCE" "$APP/Contents/Library/LaunchDaemons/${HELPER_LABEL}.plist"

print_artifact_size "Main binary before strip" "$APP/Contents/MacOS/ClashBar"
print_artifact_size "Helper binary before strip" "$APP/Contents/Library/HelperTools/$HELPER_LABEL"
strip_binary_if_enabled "Main binary" "$APP/Contents/MacOS/ClashBar"
strip_binary_if_enabled "Helper binary" "$APP/Contents/Library/HelperTools/$HELPER_LABEL"

ICON_PLIST_ENTRY=""
if [ -f "$PREPROCESSED_ICON_PATH" ]; then
  cp "$PREPROCESSED_ICON_PATH" "$APP/Contents/Resources/${APP_NAME}.icns"
  ICON_PLIST_ENTRY="<key>CFBundleIconFile</key><string>${APP_NAME}.icns</string>"
else
  echo "Warning: preprocessed icon not found at $PREPROCESSED_ICON_PATH"
fi

if [ "$BUNDLE_MIHOMO_BINARY" = "1" ]; then
  BUNDLES_MIHOMO_CORE_PLIST_VALUE="<true/>"
else
  BUNDLES_MIHOMO_CORE_PLIST_VALUE="<false/>"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>${APP_NAME}</string>
<key>CFBundleDisplayName</key><string>${APP_NAME}</string>
<key>CFBundleExecutable</key><string>ClashBar</string>
<key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>${APP_VERSION}</string>
<key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
$ICON_PLIST_ENTRY
<key>ClashBarBundlesMihomoCore</key>${BUNDLES_MIHOMO_CORE_PLIST_VALUE}
<key>NSLocationWhenInUseUsageDescription</key><string>ClashBarX uses your current Wi-Fi name to switch proxy config profiles automatically.</string>
<key>NSAppTransportSecurity</key>
<dict>
<key>NSAllowsArbitraryLoads</key><true/>
</dict>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST

CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"

if command -v codesign >/dev/null 2>&1; then
  # v1.4.0 件G G4：Helper 显式 --identifier＋strict verify（上游同款）。
  codesign --force --identifier "$HELPER_LABEL" --sign "$CODESIGN_IDENTITY" "$APP/Contents/Library/HelperTools/$HELPER_LABEL"
  codesign --force --sign "$CODESIGN_IDENTITY" "$APP"
  codesign --verify --strict -R="identifier \"$HELPER_LABEL\"" "$APP/Contents/Library/HelperTools/$HELPER_LABEL"
fi

echo "Built app: $APP"
APP_BUNDLE_BYTES="$(directory_size_bytes "$APP")"
echo "App bundle: $(format_bytes "$APP_BUNDLE_BYTES") ($APP_BUNDLE_BYTES bytes)"
