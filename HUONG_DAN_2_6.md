# YouTube MultiScreen Pro 2.6 Universal — Hướng dẫn

## Nội dung nâng cấp từ mã nguồn 2.5

1. **Sound Pad:** giữ các nút hiệu ứng, thêm khả năng phát chồng nhiều hiệu ứng và dừng tất cả; thanh âm lượng điều chỉnh những hiệu ứng đang phát. Hiệu ứng lấy từ `Effects/*.wav` hoặc file do người dùng chọn.
2. **Danh sách thông minh:** tự lưu bằng `UserDefaults` sau khi thay đổi, khôi phục khi mở lại, tìm theo tiêu đề hoặc URL, kéo thả file/link và thay đổi thứ tự. Danh sách khôi phục **không tự phát**. File cục bộ đã di chuyển có thể cần thêm lại.
3. **Âm lượng:** nút Fade In (lên 70%), Fade Out (xuống 0%) trong 2,5 giây, MC giảm âm xuống tối đa 15% và khôi phục âm lượng trước đó. Fade điều khiển mức âm thanh player TV, không bảo đảm chuyển tiếp không khoảng lặng giữa hai video YouTube.
4. **Chế độ TV an toàn:** chọn bài trong danh sách, bấm **XEM TRƯỚC BÀI CHỌN** để xem ảnh đại diện/trạng thái chuẩn bị trên Mac, sau đó **ĐƯA LÊN TV**. Bước xem trước không thay đổi video đang phát trên TV. Đây là chế độ chuẩn bị dựa trên thumbnail, **không phải** phát thử toàn bộ video độc lập.
5. **Kết nối:** kiểm tra định kỳ khả năng truy cập endpoint YouTube; hiển thị thông báo khi mất/khôi phục mạng, không tự khởi động lại bài hoặc thay đổi TV. Danh sách vẫn được lưu.
6. **Kiểm tra trước sự kiện:** đếm màn hình, kiểm tra sự hiện diện của file hiệu ứng và file cục bộ trong danh sách. Chưa kiểm tra tự động đường âm HDMI, chất lượng loa, hoặc khả năng phát video bị giới hạn nhúng.

## Tạo bộ cài trên GitHub

1. Giữ nhánh 2.5 đang ổn định. Tạo nhánh `version-2.6` từ nhánh chính.
2. Tải nội dung ZIP này lên đúng đường dẫn, gồm `Sources/main.swift`, `Info.plist`, `build-macos.sh`, `Effects/`, `.github/workflows/build-macos-pkg.yml`.
3. Trong tab Actions chọn **Build macOS Universal 2.6 PKG** và chạy `Run workflow` trên nhánh `version-2.6`. Workflow có thể tự chạy khi push vào `main`, nhưng không tự chạy khi push vào nhánh thử nghiệm.
4. Sau khi thành công, tải Artifact `YouTubeMultiScreenPro-2-6-Universal-PKG` và giải nén để lấy `.pkg`.
5. Thử trên Mac Intel và Mac Apple Silicon, kiểm tra cấp phép KEY, TV/HDMI, YouTube, MP4, hiệu ứng và lưu danh sách trước khi chia sẻ.

**Bảo mật:** không bao giờ tải `issuer_private.pem` hoặc bộ cấp KEY riêng lên GitHub. Mã nguồn chỉ chứa public key để xác minh chữ ký offline.

## Kiểm tra đã thực hiện và giới hạn

- Đã chạy kiểm tra cú pháp Swift `swiftc -frontend -parse` trên môi trường hiện tại.
- Đã kiểm tra YAML có thể parse và gói ZIP chứa đúng đường dẫn.
- **Chưa** biên dịch bằng AppKit/WebKit trên macOS, chưa chạy GitHub Actions và chưa kiểm thử ứng dụng trên Mac thật.
- Các hiệu ứng phát qua thiết bị đầu ra âm thanh mặc định của macOS; nếu muốn tách độc lập đường âm thanh TV và Mac cần thiết kế routing riêng.
- Chức năng KEY offline giữ nguyên từ mã nguồn 2.5; không tạo hay thay khóa riêng.
