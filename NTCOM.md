# OpenSend

OpenSend là bản fork của [LocalSend](https://github.com/localsend/localsend) do Công ty TNHH NTCOM tuỳ biến để dùng nội bộ.
Mã gốc thuộc về các tác giả LocalSend, phát hành theo giấy phép Apache License 2.0 (xem `LICENSE`).
"LocalSend" là tên và thương hiệu của dự án gốc; bản fork này không dùng tên đó làm tên sản phẩm.

## Thay đổi so với LocalSend gốc

- Tên hiển thị: `OpenSend` (iOS `CFBundleDisplayName`, Android `android:label`, chuỗi giao diện `en.json`, `vi.json`).
- Định danh: iOS bundle `vn.ntcomvn.opensend` (Share Extension `vn.ntcomvn.opensend.ShareExtension`),
  App Group `group.vn.ntcomvn.opensend`, Android `applicationId "vn.ntcomvn.opensend"`.
- Icon app và logo trong app: chữ "ntcom" trên nền trắng.
- Giữ nguyên giao thức LocalSend v2 (cổng 53317, multicast 224.0.0.167): OpenSend vẫn gửi nhận được với app LocalSend gốc.

## Việc còn lại trước khi phát hành

- Bỏ phần quyên góp (in-app purchase của LocalSend) bằng `support/scripts/remove_proprietary_dependencies.sh`.
- Đổi liên kết trang About, trang hỗ trợ, chính sách quyền riêng tư sang ntcomvn.com.
- macOS, Windows, Linux chưa đổi tên và định danh.
- Đăng ký App ID `vn.ntcomvn.opensend` và App Group `group.vn.ntcomvn.opensend` trên Apple Developer trước khi build iOS.

## Build

Cần Flutter theo bản ghim trong `.fvmrc` (qua `fvm`) và Rust. Chạy từ thư mục `app/`:

```bash
fvm flutter pub get
fvm dart run build_runner build
fvm dart run slang
fvm flutter build apk --release      # Android
fvm flutter build ipa --release      # iOS, chạy trên máy Mac có Xcode
```
