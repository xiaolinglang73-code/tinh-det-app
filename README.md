# Tính Dệt (Flutter iOS App)

Ứng dụng hỗ trợ công việc dệt may trên iPhone:

1. **Tab Công thức**:
   - **Tính hiệu số sợi** theo công thức `583.1 / Chỉ số`.
   - Hỗ trợ tính 2 chiều (`Chỉ số → Hiệu số` và `Hiệu số → Chỉ số`), nhập dấu phẩy/chấm thập phân, nhập sợi xe (vd `40/2`), chọn nhanh chỉ số phổ biến, sao chép kết quả và lưu lịch sử tính gần đây.
   - Cấu trúc tách riêng giúp dễ dàng bổ sung thêm nhiều công thức dệt khác sau này.

2. **Tab Công nghệ**:
   - Lưu ảnh công nghệ (chọn từ Thư viện ảnh hoặc chụp bằng Camera, hỗ trợ nhiều ảnh cho 1 công nghệ) kèm **Tên công nghệ** và **Ghi chú**.
   - **Tra cứu cực nhanh**: gõ tên công nghệ (có dấu hoặc không dấu đều ra) để hiển thị ngay ảnh công nghệ đó.
   - Bấm vào ảnh để phóng to (pinch-to-zoom) xem rõ chi tiết; hỗ trợ Sửa và Xóa.
   - Lưu hoàn toàn offline trong bộ nhớ ứng dụng (lưu tên file tương đối để không bị mất ảnh khi cài lại/cập nhật trên iOS).

---

## Cách build ra file `.ipa` từ Windows (miễn phí qua GitHub Actions)

Vì build `.ipa` yêu cầu macOS + Xcode, dự án đã tích hợp sẵn workflow tại `.github/workflows/build-ipa.yml` chạy trên máy chủ macOS miễn phí của GitHub.

### Bước 1: Đẩy mã nguồn lên GitHub
Tạo 1 repository mới trên GitHub (ví dụ `tinh-det-app`, có thể để **Private** hoặc **Public**), sau đó chạy trong thư mục dự án:

```powershell
git init
git add .
git commit -m "Initial commit: Tinh Det app"
git branch -M main
git remote add origin https://github.com/<TEN_GITHUB_CUA_BAN>/<TEN_REPO>.git
git push -u origin main
```

### Bước 2: Tải file `TinhDet.ipa`
1. Mở repository trên GitHub → chọn tab **Actions**.
2. Chọn lần chạy **Build iOS IPA** mới nhất (đợi khoảng 5–8 phút để chạy xong).
3. Kéo xuống mục **Artifacts** ở cuối trang → bấm tải **TinhDet-iOS-IPA** → giải nén sẽ có file `TinhDet.ipa`.

### Bước 3: Cài `TinhDet.ipa` lên iPhone (từ Windows)
- Dùng **Sideloadly** (https://sideloadly.io/) hoặc **AltStore** trên Windows, cắm cáp iPhone, kéo file `TinhDet.ipa` vào và nhập Apple ID để cài trực tiếp (không cần tài khoản Apple Developer trả phí).
- Nếu máy dùng **TrollStore**, có thể cài trực tiếp file `TinhDet.ipa` không giới hạn 7 ngày.
