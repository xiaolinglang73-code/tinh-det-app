#!/usr/bin/env bash
set -euo pipefail

PLIST="ios/Runner/Info.plist"
ICON_SRC="assets/icon/app_icon.png"
APPICONSET="ios/Runner/Assets.xcassets/AppIcon.appiconset"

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

# Tên hiển thị thương hiệu trên màn hình chính iPhone
set_plist_string "CFBundleDisplayName" "YIDOAN"

# Quyền Camera & Thư viện ảnh trên iOS
set_plist_string "NSCameraUsageDescription" "Ứng dụng cần quyền mở Camera để chụp trực tiếp ảnh công nghệ và ghi chú."
set_plist_string "NSPhotoLibraryUsageDescription" "Ứng dụng cần quyền truy cập thư viện ảnh để chọn ảnh công nghệ và ghi chú."
set_plist_string "NSPhotoLibraryAddUsageDescription" "Ứng dụng cần quyền lưu ảnh công nghệ và ghi chú."
set_plist_string "NSMicrophoneUsageDescription" "Ứng dụng chỉ sử dụng ống kính Camera để chụp ảnh."

# Cho phép mở trực tiếp file Excel (.xlsx) và file sao lưu (.zip) từ Tệp / Zalo vào app
/usr/libexec/PlistBuddy -c "Add :UIFileSharingEnabled bool true" "$PLIST" >/dev/null 2>&1 || \
  /usr/libexec/PlistBuddy -c "Set :UIFileSharingEnabled true" "$PLIST"
/usr/libexec/PlistBuddy -c "Add :LSSupportsOpeningDocumentsInPlace bool true" "$PLIST" >/dev/null 2>&1 || \
  /usr/libexec/PlistBuddy -c "Set :LSSupportsOpeningDocumentsInPlace true" "$PLIST"

# Bảo đảm iOS Deployment Target tối thiểu 14.0 (không hạ xuống nếu template cao hơn)
PBXPROJ="ios/Runner.xcodeproj/project.pbxproj"
if [ -f "$PBXPROJ" ]; then
  sed -i '' -E 's/IPHONEOS_DEPLOYMENT_TARGET = ([89]|1[0-3])\.[0-9]+;/IPHONEOS_DEPLOYMENT_TARGET = 14.0;/g' "$PBXPROJ"
fi
PODFILE="ios/Podfile"
if [ -f "$PODFILE" ]; then
  sed -i '' -E "s/# platform :ios, '[0-9.]+'/platform :ios, '14.0'/g; s/platform :ios, '[0-9.]+'/platform :ios, '14.0'/g" "$PODFILE"
  python3 - <<'PY'
from pathlib import Path

podfile = Path("ios/Podfile")
text = podfile.read_text(encoding="utf-8")

if "PERMISSION_CAMERA=1" not in text:
    hook = "flutter_additional_ios_build_settings(target)"
    inject = """flutter_additional_ios_build_settings(target)
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '14.0'
      defs = config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] || ['$(inherited)']
      defs = [defs] if defs.is_a?(String)
      defs << 'PERMISSION_CAMERA=1' unless defs.include?('PERMISSION_CAMERA=1')
      defs << 'PERMISSION_PHOTOS=1' unless defs.include?('PERMISSION_PHOTOS=1')
      config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] = defs
    end"""
    if hook in text:
        text = text.replace(hook, inject, 1)
    else:
        text += """

post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '14.0'
      config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)', 'PERMISSION_CAMERA=1', 'PERMISSION_PHOTOS=1']
    end
  end
end
"""
    podfile.write_text(text, encoding="utf-8")
PY
fi

# Tự động xuất toàn bộ bộ icon iPhone chuẩn Apple từ assets/icon/app_icon.png (1024x1024)
if [ -f "$ICON_SRC" ] && [ -f "$APPICONSET/Contents.json" ]; then
  python3 - <<'PY'
import json
import subprocess
from pathlib import Path

src = Path("assets/icon/app_icon.png")
iconset = Path("ios/Runner/Assets.xcassets/AppIcon.appiconset")
contents = json.loads((iconset / "Contents.json").read_text(encoding="utf-8"))

for entry in contents.get("images", []):
    filename = entry.get("filename")
    size_str = entry.get("size", "")
    scale_str = entry.get("scale", "1x").replace("x", "")
    if not filename or "x" not in size_str:
        continue
    w_pt = float(size_str.split("x")[0])
    scale = float(scale_str)
    px = int(round(w_pt * scale))
    dest = iconset / filename
    subprocess.run(
        ["sips", "-z", str(px), str(px), str(src), "--out", str(dest)],
        check=True,
        stdout=subprocess.DEVNULL,
    )
print("Generated all iOS AppIcon sizes for YIDOAN successfully.")
PY
fi

echo "Configured iOS Info.plist, permissions, and YIDOAN AppIcon successfully."
