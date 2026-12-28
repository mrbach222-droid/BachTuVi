# Tử Vi Đẩu Số & Tướng Pháp Toàn Thư — iOS

Ứng dụng iOS SwiftUI bọc giao diện HTML hiện có bằng WKWebView. Mã nguồn HTML nằm tại `Web/tu_vi_app.html`.

## GitHub Actions
Mỗi lần push lên `main` hoặc chạy thủ công workflow **Build Tử Vi Toàn Thư iOS IPA**, GitHub Actions sẽ build ứng dụng trên macOS và tạo artifact `TuViDauSo-unsigned-IPA`.

IPA được build chưa ký (unsigned). Muốn cài lên iPhone theo cách thông thường cần ký bằng chứng chỉ và provisioning profile phù hợp.

## Tính năng
- Giao diện HTML chạy cục bộ trong ứng dụng.
- Lưu hồ sơ bằng WebKit localStorage.
- Xuất JSON qua iOS Share Sheet.
- Nhập JSON qua trình chọn tệp của iOS.
- In báo cáo qua giao diện in hệ thống.

## Cấu hình
- Display name: Tử Vi Toàn Thư
- Bundle ID: `vn.mrbach222.tuvi`
- iOS deployment target: 16.0

## Build local
Cài XcodeGen rồi chạy:

```bash
xcodegen generate --spec project.yml
xcodebuild -project TuViDauSo.xcodeproj -scheme TuViDauSo -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
```
