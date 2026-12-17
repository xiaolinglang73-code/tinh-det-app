#!/usr/bin/env bash
set -euo pipefail

PLIST="ios/Runner/Info.plist"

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

# Quyền Camera & Thư viện ảnh trên iOS (permission_handler_apple SPM tự động nhận diện từ Info.plist & biến môi trường)
set_plist_string "NSCameraUsageDescription" "Ứng dụng cần quyền mở Camera để chụp trực tiếp bảng công nghệ dệt."
set_plist_string "NSPhotoLibraryUsageDescription" "Ứng dụng cần quyền truy cập thư viện ảnh để chọn ảnh công nghệ dệt."
set_plist_string "NSPhotoLibraryAddUsageDescription" "Ứng dụng cần quyền lưu ảnh công nghệ dệt."
set_plist_string "NSMicrophoneUsageDescription" "Ứng dụng chỉ sử dụng ống kính Camera để chụp ảnh công nghệ."

echo "Configured iOS Info.plist permissions and display name successfully."
