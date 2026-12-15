# Tính giá xây dựng (xaydung_calc)

App Flutter nội bộ: tính diện tích, đơn giá thiết kế/xây dựng, lưu nhiều công trình, xuất báo giá PDF.

## Build APK bằng GitHub Actions
1. Giải nén, đẩy toàn bộ nội dung lên một repo GitHub (nhánh `main`).
2. Vào tab **Actions** → workflow **Build APK** (tự chạy khi push, hoặc bấm *Run workflow*).
3. Khi xong, mở lần chạy đó → mục **Artifacts** → tải `xaydung-calc-apk` → giải nén ra `app-release.apk`.

Thư mục `android/` được workflow tự tạo, không cần có sẵn trong repo.

Font Roboto (Apache 2.0) nằm trong `assets/fonts/` để PDF hiển thị đúng tiếng Việt.
