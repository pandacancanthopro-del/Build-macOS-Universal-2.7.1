# YouTube MultiScreen Pro 2.7 Universal

## Thay đổi
- Nút 🎙 TÌM BẰNG GIỌNG NÓI dùng Speech framework (vi-VN), yêu cầu quyền micro và nhận dạng giọng nói. Kết quả đưa vào ô tìm kiếm; nút 🔎 TÌM YOUTUBE tìm trên YouTube.
- Thanh chia trái/phải NSSplitView: kéo trực tiếp, ghi nhớ tỷ lệ chia, ghim/mở ghim và đặt lại mặc định.
- Cập nhật tên phiên bản, Info.plist, workflow 2.7; giữ KEY offline và các chức năng 2.6.

## Cài qua GitHub
1. Tạo nhánh version-2.7 từ main để giữ bản 2.6.
2. Thay Sources/main.swift, Info.plist, build-macos.sh từ ZIP vào repository.
3. Đưa .github/workflows/build-macos-pkg.yml lên đúng đường dẫn. Nếu có workflow main.yml cũ, tránh chạy đồng thời cả hai.
4. Actions > Build macOS Universal 2.7 PKG > Run workflow; tải artifact PKG sau khi thành công.
5. Cài trên Mac và cấp quyền Microphone, Speech Recognition trong System Settings > Privacy & Security.

## Trạng thái
- Đã kiểm tra parse cú pháp Swift, YAML, plist và ZIP.
- Chưa biên dịch hoặc thử micro trên macOS thật. Speech có thể cần Internet, tùy macOS/ngôn ngữ.
- Chưa tái cấu trúc toàn bộ các hàng nút tự co giãn, để tránh ảnh hưởng bản đang ổn định.
- Không tải issuer_private.pem lên GitHub.
