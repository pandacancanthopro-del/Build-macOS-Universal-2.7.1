# YouTube MultiScreen Pro 2.7.1 – Universal Legacy (macOS 11+)

Đây là mã nguồn nâng cấp từ đúng bản 2.7 Universal. ZIP này KHÔNG phải bộ cài .pkg.

## Thay đổi
- Đặt LSMinimumSystemVersion = 11.0 và build cả Intel x86_64 / Apple Silicon arm64 với deployment target macOS 11.0.
- Thay cổng IOKit mặc định bằng giá trị 0, để tránh tham chiếu hằng kIOMainPortDefault chỉ có từ macOS 12. Thuật toán lấy IOPlatformUUID, SHA256, khóa công khai Ed25519, bundle ID, định dạng KEY và đường dẫn license.key không đổi. KEY hợp lệ vẫn dành cho chính máy đã cấp và không phải tạo lại chỉ vì nâng bản này (nếu UUID thực tế không đổi).
- Giữ các tính năng, giao diện, lưu danh sách, cài đặt, thư mục âm thanh và giọng nói từ 2.7. Chỉ thay tiêu đề phiên bản/giới thiệu và mã cổng IOKit.
- Build sẽ kiểm tra mục tiêu Mach-O của từng kiến trúc. Workflow kiểm tra cả hai kiến trúc, plist và phiên bản trước khi đóng gói.

## Tạo PKG trên GitHub Actions (khuyên dùng khi đang dùng Windows)
1. Sao lưu mã nguồn/repository 2.7 đang hoạt động trước khi cập nhật.
2. Giải nén ZIP này, đưa các file vào đúng thư mục gốc repository. Thay Sources/main.swift, Info.plist, build-macos.sh, .github/workflows/build-macos-pkg.yml; giữ thư mục Effects đầy đủ. Đưa tài liệu mới này vào repository nếu muốn.
3. Đảm bảo workflow mới ở đúng đường dẫn .github/workflows/build-macos-pkg.yml (không chạy nhầm workflow main.yml cũ). Không upload khóa riêng issuer_private.pem.
4. Commit lên main (có thể sao lưu bằng branch/tag trước); vào Actions, chọn "Build macOS Universal Legacy 2.7.1 PKG", bấm Run workflow nếu chưa tự chạy.
5. Chờ các bước build và kiểm tra đều xanh. Kéo xuống Artifacts tải "YouTubeMultiScreenPro-2-7-1-Universal-Legacy-PKG", giải nén để lấy YouTubeMultiScreenPro_2_7_1_Universal_Legacy.pkg.
6. Cài lên máy khách. Nếu cần, thoát hẳn app 2.7 trước khi cập nhật. Sau khi cài, mở Finder > Applications > YouTube MultiScreen Pro. Không xóa thư mục Application Support hoặc license.key.

## Nếu có máy Mac với Xcode / Command Line Tools phù hợp
Chạy các lệnh từ thư mục mã nguồn:
```bash
chmod +x build-macos.sh
CI=true ./build-macos.sh
mkdir -p pkgroot/Applications dist
ditto "build/YouTube MultiScreen Pro.app" "pkgroot/Applications/YouTube MultiScreen Pro.app"
pkgbuild --root pkgroot --identifier vn.vitinhtrinhnuisap.youtubemultiscreen.pkg --version 2.7.1 --install-location / "dist/YouTubeMultiScreenPro_2_7_1_Universal_Legacy.pkg"
```
Cần dùng Xcode/SDK có hỗ trợ deployment target macOS 11. Không thể tạo PKG native hợp lệ trực tiếp từ môi trường Windows/Linux hiện tại bằng script này.

## Kiểm tra trên macOS 11.6.5 trước khi giao khách
- Mở ứng dụng từ Applications; kiểm tra không còn cảnh báo yêu cầu macOS 12.
- Kiểm tra mã máy không phải UNKNOWN; kích hoạt bằng KEY đúng máy nếu chưa có.
- Phát một MP4 local, video YouTube được phép nhúng, chuyển LED OUT, preview, âm lượng, danh sách chờ và hiệu ứng.
- Thử tìm bằng giọng nói sau khi cấp quyền Microphone và Speech Recognition trong System Preferences > Security & Privacy. Nếu không khả dụng, tìm bằng chữ như cũ.
- Thử trên Intel và Apple Silicon nếu có.
- Bộ cài vẫn chưa được ký Developer ID và notarize; kiểm tra nguồn gốc trước khi mở. Không tắt Gatekeeper toàn hệ thống.

## Trạng thái xác minh
Đã kiểm tra mã nguồn, diff với bản 2.7, cấu hình plist, YAML, cú pháp Bash và tính toàn vẹn tài nguyên/ZIP. Chưa chạy swiftc hay pkgbuild trên macOS vì môi trường hiện tại là Linux; chỉ khi GitHub Actions build thành công mới có PKG mới. Chưa chạy thử trên Big Sur thật. Khả năng phát YouTube trên WebKit cũ và nhận dạng giọng nói còn phụ thuộc hệ điều hành, dịch vụ và kết nối. Các hướng dẫn 2.7 trở về trước đi kèm là tài liệu lịch sử; ưu tiên sử dụng hướng dẫn 2.7.1 này.
