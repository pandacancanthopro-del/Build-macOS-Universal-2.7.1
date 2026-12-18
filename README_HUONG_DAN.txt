YOUTUBE MULTISCREEN PRO macOS 2.0 NATIVE ALPHA
Nguồn tham chiếu: YouTubeMultiScreenPro Windows 1.3.3 do người dùng cung cấp.

ĐÂY LÀ ỨNG DỤNG macOS NATIVE, KHÔNG PHẢI WEB REMOTE.
Giao diện riêng AppKit, trình duyệt YouTube WKWebView nằm bên trái, màn hình TV riêng, danh sách chờ bên phải.

TÍNH NĂNG ĐÃ VIẾT MÃ:
- Trình duyệt YouTube nhúng; dán/mở link; lấy link đang xem.
- Chọn màn hình Mac/HDMI; BẬT/TẮT LED OUT tạo cửa sổ không viền trên màn hình đã chọn.
- Phát YouTube bằng IFrame Player API, play/pause/stop, tua +/-10 giây, âm lượng.
- Phát MP4/MOV/M4V từ ổ đĩa bằng AVPlayer, riêng trên TV.
- Danh sách chờ, thêm bài đang xem, phát/xóa/đổi thứ tự.
- Hiệu ứng WAV độc lập, chỉnh âm lượng và dừng hiệu ứng.

CHƯA TRIỂN KHAI / CHƯA ĐƯỢC KIỂM THỬ:
- Khung preview video thực tế (hiện chỉ hiển thị tên/trạng thái).
- Android Remote, key offline, 10 ô phát nhanh, kéo thả danh sách chờ, sửa/tùy chỉnh hiệu ứng, thời gian thực, tự phát kế tiếp trong mọi tình huống.
- Tương thích đăng nhập YouTube trong WKWebView; phát nhạc YouTube phụ thuộc chính sách nhúng, kết nối mạng và khả năng autoplay.
- Chưa biên dịch/kiểm thử trên Mac; không có file DMG đã ký.

CÁCH BUILD TRÊN MAC:
1. Cần macOS 12+ và Swift compiler (Xcode hoặc Command Line Tools).
2. Mở Terminal tại thư mục này, chạy: chmod +x build-macos.sh && ./build-macos.sh
3. File ứng dụng tạo tại: build/YouTube MultiScreen Pro.app
4. Kết nối HDMI, dùng màn hình mở rộng (không phải mirror), chọn màn hình TV và bấm BẬT LED OUT.

CHÚ Ý VỚI MACBOOK AIR 2015 4GB RAM / Ổ GẦN ĐẦY:
- Việc cài Xcode Command Line Tools có thể không thực hiện được nếu thiếu dung lượng.
- Nên giải phóng tối thiểu 15-25GB trước khi cài toolchain.
- Tốt nhất biên dịch trên một máy Mac khác có đủ dung lượng, sau đó chép file .app về MacBook.
- Bản build chưa ký có thể cần nhấp chuột phải > Open lần đầu.

AN TOÀN: Không chuyển private key/khóa cấp license từ thư mục AUTHOR_ONLY sang Mac.
