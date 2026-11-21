# Phát hành OpenSend lên App Store và Google Play

Tài liệu cho Công ty TNHH NTCOM. Định danh: iOS/macOS `vn.ntcomvn.opensend`, Android `vn.ntcomvn.opensend`.
Phiên bản giữ theo LocalSend (`app/pubspec.yaml`, hiện `1.18.2+64`) vì CI kiểm khớp với `cli/Cargo.toml` và bộ cài Windows.

## 1. Apple (App Store)

### 1.1 Việc làm một lần trên developer.apple.com
1. Identifiers > App IDs: tạo `vn.ntcomvn.opensend` và `vn.ntcomvn.opensend.ShareExtension`.
   Bật capability: App Groups, Push Notifications (entitlement `aps-environment` có sẵn từ LocalSend).
2. Identifiers > App Groups: tạo `group.vn.ntcomvn.opensend`, gán cho cả hai App ID trên.
3. Xin quyền multicast (bắt buộc, `Runner.entitlements` đã khai `com.apple.developer.networking.multicast`;
   chưa được cấp thì Xcode không ký được bản phát hành). Gửi form
   https://developer.apple.com/contact/request/networking-multicast với nội dung ở mục 1.4.
4. App Store Connect > My Apps > "+": tên `OpenSend`, ngôn ngữ chính Tiếng Việt, bundle `vn.ntcomvn.opensend`, SKU `opensend`.

### 1.2 Build và nộp (trên Mac có Xcode)
```bash
cd app
flutter pub get
dart run build_runner build -d
dart run slang
flutter build ipa --release
open build/ios/archive/Runner.xcarchive   # Xcode Organizer > Distribute App > App Store Connect
```
Lần đầu mở `ios/Runner.xcworkspace`, chọn Team NTCOM ở cả target Runner và ShareExtension.

### 1.3 Nội dung trang App Store
- Tên: `OpenSend`. Phụ đề (≤ 30 ký tự): `Gửi file LAN, lưu lên NAS`
- Danh mục: Productivity (Năng suất). Giá: Miễn phí. Không có mua hàng trong app.
- Mô tả: dùng `fastlane/metadata/android/vi/full_description.txt` (bản tiếng Anh ở `en-US/`).
- Từ khoá: `gửi file,airdrop,lan,wifi,nas,synology,qnap,webdav,chia sẻ,truyền file`
- URL hỗ trợ: https://ntcomvn.com/opensend . URL chính sách quyền riêng tư: https://ntcomvn.com/opensend/privacy
- App Privacy: "Data Not Collected" (app không gửi dữ liệu nào về NTCOM; xem mục 3).
- Ảnh chụp màn hình: iPhone 6.9" (1320 x 2868) và iPad 13" (2064 x 2752), tối thiểu 3 ảnh mỗi loại.

### 1.4 Ghi chú cho người duyệt và đơn xin multicast
App Review Notes (tiếng Anh):
```
OpenSend transfers files between devices on the same local network (no server, no account).
To test: install OpenSend (or the open source LocalSend app) on a second device on the same Wi-Fi,
open both apps, the devices appear on the Send tab. The app is based on LocalSend (Apache 2.0) and adds
"Save to NAS" (Settings > Receive > Save to NAS): received files are copied to the user's own NAS over WebDAV.
No data is sent to the developer.
```
Đơn xin multicast:
```
OpenSend discovers nearby devices on the local network by sending and receiving UDP multicast
announcements (group 224.0.0.167, port 53317, protocol compatible with LocalSend). Each device then
connects directly over HTTPS to transfer files. Multicast is only used inside the user's local network.
```

## 2. Google (Google Play)

### 2.1 Khoá ký (làm một lần, giữ khoá cẩn thận, mất là không cập nhật được app)
```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
cat > key.properties <<EOF
storePassword=<mật khẩu>
keyPassword=<mật khẩu>
keyAlias=upload
storeFile=../../../secrets/upload-keystore.jks
EOF
base64 -w0 upload-keystore.jks   # dán vào secret OPENSEND_KEYSTORE_B64
base64 -w0 key.properties        # dán vào secret OPENSEND_KEY_PROPERTIES_B64
```
Bật Play App Signing khi tạo app (Google giữ khoá phát hành, mình giữ khoá upload).

### 2.2 Build tự động
GitHub > Actions > "OpenSend Android release" > Run workflow. Kết quả: AAB + APK trong mục Artifacts.
Có secret `PLAY_SERVICE_ACCOUNT_JSON` thì AAB tự lên track đã chọn. Lần đầu phải tải AAB lên tay trong
Play Console (Google chưa cho API tải lên app chưa từng có bản nào), để `play_status` là `draft`.

### 2.3 Nội dung trang Google Play
`fastlane/metadata/android/vi/` và `en-US/` (tên, mô tả ngắn ≤ 80 ký tự, mô tả đầy đủ).
Data safety: không thu thập, không chia sẻ dữ liệu; dữ liệu truyền đi được mã hoá.
Quyền nhạy cảm cần giải trình nếu Play hỏi: truy cập file/ảnh để gửi và lưu file người dùng chọn.

## 3. Chính sách quyền riêng tư (đăng tại https://ntcomvn.com/opensend/privacy)

**Chính sách quyền riêng tư của OpenSend**

OpenSend do Công ty TNHH NTCOM phát triển. App gửi file trực tiếp giữa các thiết bị trong cùng mạng nội bộ.

- NTCOM không thu thập, không lưu trữ và không chia sẻ dữ liệu cá nhân hay nội dung file của người dùng. App không có máy chủ trung gian, không có quảng cáo, không có công cụ theo dõi.
- File và tin nhắn đi thẳng giữa các thiết bị của người dùng, được mã hoá bằng HTTPS.
- Tên thiết bị, địa chỉ IP nội bộ được phát trong mạng nội bộ để các thiết bị tìm thấy nhau.
- Tính năng "Lưu lên NAS" (tuỳ chọn) gửi file tới máy chủ NAS do chính người dùng cấu hình. Tài khoản và mật khẩu NAS chỉ lưu trên thiết bị, trong Keychain (iOS) hoặc Keystore (Android).
- Quyền truy cập mạng nội bộ, ảnh và file chỉ dùng để gửi và lưu file theo thao tác của người dùng.

Liên hệ: Công ty TNHH NTCOM, hotline 0986.397.886, https://ntcomvn.com

**OpenSend Privacy Policy (English)**

OpenSend is developed by NTCOM Co., Ltd. NTCOM does not collect, store or share any personal data or file
content. Files go directly between the user's devices on the local network, encrypted with HTTPS. The optional
"Save to NAS" feature sends files only to a NAS configured by the user; NAS credentials stay on the device.
