#!/usr/bin/env bash
set -euo pipefail

PLIST="ios/Runner/Info.plist"
PODFILE="ios/Podfile"

if [ ! -f "$PLIST" ]; then
  echo "ERROR: $PLIST not found"
  exit 1
fi

set_plist_string() {
  local key="$1"
  local value="$2"
  if /usr/libexec/PlistBuddy -c "Print :$key" "$PLIST" >/dev/null 2>&1; then
    /usr/libexec/PlistBuddy -c "Set :$key $value" "$PLIST"
  else
    /usr/libexec/PlistBuddy -c "Add :$key string $value" "$PLIST"
  fi
}

# Tên hiển thị trên màn hình chính iPhone
set_plist_string "CFBundleDisplayName" "Tính Dệt"

# Quyền Camera & Thư viện ảnh trên iOS
set_plist_string "NSCameraUsageDescription" "Ứng dụng cần quyền mở Camera để chụp trực tiếp bảng công nghệ dệt."
set_plist_string "NSPhotoLibraryUsageDescription" "Ứng dụng cần quyền truy cập thư viện ảnh để chọn ảnh công nghệ dệt."
set_plist_string "NSPhotoLibraryAddUsageDescription" "Ứng dụng cần quyền lưu ảnh công nghệ dệt."
set_plist_string "NSMicrophoneUsageDescription" "Ứng dụng chỉ sử dụng ống kính Camera để chụp ảnh công nghệ."

# Tạo sẵn ios/Podfile chuẩn từ Flutter SDK nếu chưa tồn tại (Flutter thường chỉ tạo Podfile khi bắt đầu build)
if [ ! -f "$PODFILE" ]; then
  FLUTTER_BIN="$(command -v flutter)"
  FLUTTER_ROOT_DIR="$(cd "$(dirname "$FLUTTER_BIN")/.." && pwd)"
  TEMPLATE_PODFILE="$FLUTTER_ROOT_DIR/packages/flutter_tools/templates/cocoapods/Podfile-ios"
  if [ -f "$TEMPLATE_PODFILE" ]; then
    cp "$TEMPLATE_PODFILE" "$PODFILE"
    echo "Copied official Podfile-ios template to $PODFILE"
  fi
fi

# Kích hoạt macro PERMISSION_CAMERA=1 và PERMISSION_PHOTOS=1 cho permission_handler_apple
if [ -f "$PODFILE" ]; then
  python3 - <<'PY'
from pathlib import Path

podfile = Path("ios/Podfile")
text = podfile.read_text(encoding="utf-8")

needle = "flutter_additional_ios_build_settings(target)"
snippet = """flutter_additional_ios_build_settings(target)
    target.build_configurations.each do |config|
      config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= [
        '$(inherited)',
        'PERMISSION_CAMERA=1',
        'PERMISSION_PHOTOS=1',
      ]
    end"""

if "PERMISSION_CAMERA=1" not in text and needle in text:
    text = text.replace(needle, snippet, 1)

podfile.write_text(text, encoding="utf-8")
print("Updated ios/Podfile with PERMISSION_CAMERA=1 and PERMISSION_PHOTOS=1")
PY
fi

echo "Configured iOS Info.plist and Podfile permissions successfully."
