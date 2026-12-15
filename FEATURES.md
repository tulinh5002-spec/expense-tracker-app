# DoctorĐồng · Kiểm kê tính năng ngày 14/12/2026

Phạm vi là dự án Flutter chính dùng Firebase 40788. Bảng này dựa trên đường dẫn màn hình và mã xử lý trong lib, chưa phải kết quả kiểm thử bằng tài khoản thật. Thư mục expense-tracker-app/ là bản tham khảo riêng.

## Chức năng đã có trước đợt này

| Khu vực | Có thể sử dụng | Giới hạn cần nhớ |
| --- | --- | --- |
| Tài khoản | Đăng ký, email và mật khẩu, Google, hồ sơ, ảnh đại diện, đổi mật khẩu, đăng xuất và yêu cầu xóa tài khoản | Sinh trắc học mở phiên đã lưu trên trình duyệt với tài khoản đăng nhập mật khẩu. Thông tin phiên chỉ cho thiết bị hiện tại. |
| Ví và sổ giao dịch | Thêm và đổi tên ví, số dư, ẩn số tiền ở trang chủ, thu, chi, chuyển ví, xem giao dịch gần đây hoặc toàn bộ | Bộ lọc nâng cao và đối soát ngân hàng chưa có màn hình riêng. |
| Danh mục và ngân sách | Danh mục mặc định, danh mục tự tạo, hạn mức tháng và cảnh báo trong ứng dụng | Hạn mức áp dụng theo tháng. |
| Phân tích | Tuần, tháng, năm, biểu đồ cột có chi tiết, phân bố theo danh mục, tỷ lệ tiết kiệm, báo cáo tháng | Tỷ lệ tiết kiệm không quản lý tiền dành riêng cho từng mục tiêu. |
| AI và hóa đơn | Chat, gợi ý tài chính, ghi khoản chi từ chat, OCR hóa đơn bằng máy ảnh hoặc chọn ảnh | Chưa có dự báo chủ động hoặc phát hiện bất thường tự động. |
| Tiện ích | Thông báo biến động, CSV theo ngày, sao lưu JSON, trợ giúp và đánh giá cá nhân | Chưa có nhập lại bản sao, PDF hoặc XLSX gốc. |
| Cá nhân hóa | Năm ngôn ngữ cho giao diện Flutter, giữ nguyên dữ liệu người dùng, quy đổi ngoại tệ tự động ở trang chủ | Sổ giao dịch và các công cụ mới vẫn dùng VND. |

## Chức năng bổ sung

Mã trong `lib/features/page/planning/`. Mở ba công cụ dưới cụm ví ở Trang chủ. Dấu chấm báo có kế hoạch đến hạn. Dữ liệu kế hoạch được lưu riêng theo tài khoản trong `Plans` và `PlanEntries`, có trong bản sao JSON.

- **Lịch thu chi** dùng các giao dịch hiện có, chuyển tháng, chọn ngày. Độ đậm màu đỏ theo tổng chi so với ngày chi cao nhất trong tháng. Chấm xanh đánh dấu ngày có thu. Chuyển ví không tính vào tổng thu chi.
- **Tiết kiệm** tạo, sửa, theo dõi mục tiêu và số tiền cần dành mỗi ngày. Nạp từ ví hoặc rút về ví cập nhật số dư và lịch sử cùng lúc. Khoản đã dành nằm ngoài số dư ví. Rút hết trước khi xóa mục tiêu.
- **Vay nợ** theo dõi đi vay, cho vay, ngày hẹn, số còn lại, trả hoặc thu từng phần và lịch sử. Sổ này không tự thay đổi số dư ví, không tính lãi.
- **Thêm → Nhập nhanh bằng giọng nói** nhận một câu tiếng Việt có một số tiền, ví dụ “Ăn sáng 35 nghìn”. Dùng trình nhận dạng của trình duyệt nếu hỗ trợ. Có thể nhập bằng bàn phím, xem lại và sửa trước khi lưu. Không ghi âm nền.

## Các đề xuất còn lại

Chưa thấy luồng hoàn chỉnh cho ví chung phân quyền, chia hóa đơn, quản lý thuê bao riêng, điểm sức khỏe tài chính, thành tựu, bộ chủ đề sáng/tối, sáu chiếc lọ, bản đồ chi tiêu, danh sách mua sắm, thanh toán QR, chế độ ngoại tuyến có xử lý xung đột và trang quản trị. Các đề xuất này chưa nằm trong bốn chức năng ưu tiên đã làm.

## Nhắc nhở thanh toán

Mở Cài đặt → Nhắc nhở định kỳ để thêm, sửa hoặc xóa khoản cần trả theo tuần, tháng, năm. Chọn nhắc trước 0, 1, 3, 5 hoặc 7 ngày. Trang chủ hiện tối đa ba khoản chưa trả gần hạn. Chuông trên Trang chủ tổng hợp nhắc nhở, khoản đã trả, thu chi và cảnh báo từ 80% ngân sách. Cài đặt → Xem thông báo vẫn giữ nhật ký biến động ví.

Khi xác nhận Đã trả, bỏ chọn ghi chi nếu đã thanh toán ngoài ứng dụng. Khi ghi chi, ứng dụng kiểm tra ví và số dư, cập nhật ví và trạng thái trong cùng giao dịch. Trạng thái thanh toán tính theo tuần bắt đầu thứ Hai, tháng hoặc năm hiện tại. Dữ liệu nằm trong RecurringReminders, trạng thái đã đọc lưu trên thiết bị. Web chỉ hiển thị trong ứng dụng. Bản Android/iOS đặt lịch trên thiết bị tạo hoặc sửa nhắc nhở vào 9 giờ Việt Nam nếu được cấp quyền.
