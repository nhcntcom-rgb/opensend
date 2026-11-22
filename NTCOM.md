# OpenSend

OpenSend là bản fork của [LocalSend](https://github.com/localsend/localsend) do Công ty TNHH NTCOM tuỳ biến để dùng nội bộ.
Mã gốc thuộc về các tác giả LocalSend, phát hành theo giấy phép Apache License 2.0 (xem `LICENSE`).
"LocalSend" là tên và thương hiệu của dự án gốc; bản fork này không dùng tên đó làm tên sản phẩm.

## Thay đổi so với LocalSend gốc

- Tên hiển thị: `OpenSend` (iOS `CFBundleDisplayName`, Android `android:label`, chuỗi giao diện `en.json`, `vi.json`).
- Định danh: iOS bundle `vn.ntcomvn.opensend` (Share Extension `vn.ntcomvn.opensend.ShareExtension`),
  App Group `group.vn.ntcomvn.opensend`, Android `applicationId "vn.ntcomvn.opensend"`.
- Icon app và logo trong app: máy bay giấy trong vòng cung, nền xanh NTCOM (anh Cường chọn phương án C ngày 22/11/2026).
- Giữ nguyên giao thức LocalSend v2 (cổng 53317, multicast 224.0.0.167): OpenSend vẫn gửi nhận được với app LocalSend gốc.

## Đã thêm cho NTCOM

- Lưu lên NAS qua WebDAV (Cài đặt > Nhận > Lưu lên NAS), tự thử lại khi lỗi mạng, "Tải lại lên NAS" trong lịch sử.
- Gỡ mua hàng trong app (quyên góp) của LocalSend; link About, quyền riêng tư trỏ về ntcomvn.com (`app/lib/config/ntcom.dart`).
- macOS, Windows đổi tên và định danh; Linux giữ `APPLICATION_ID` cũ để không vỡ script đóng gói.

## Phát hành

Xem `docs/STORE_RELEASE.md` (App Store, Google Play, chính sách quyền riêng tư, workflow `OpenSend Android release`).

## Build

Cần Flutter theo bản ghim trong `.fvmrc` (qua `fvm`) và Rust. Chạy từ thư mục `app/`:

```bash
fvm flutter pub get
fvm dart run build_runner build
fvm dart run slang
fvm flutter build apk --release      # Android
fvm flutter build ipa --release      # iOS, chạy trên máy Mac có Xcode
```
