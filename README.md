# Ôn tập Flutter — 300 câu trắc nghiệm song ngữ (INT1449, chủ đề 32)

## Mục đích
App ôn tập 300 câu trắc nghiệm Flutter song ngữ Anh – Việt, chia thành 20 khối kiến thức.
Giao diện theo hướng A (sáng, thẻ lưới; màu và độ tương phản khai báo trong `lib/presentation/app_theme.dart`).
Đã có: nạp dữ liệu từ JSON, luyện tập theo khối (đúng/sai và giải thích ngay), thi thử bốc đề theo tỉ lệ các khối,
thống kê theo khối, làm lại câu sai, xem lại chi tiết từng lần thi trong lịch sử thống kê (đáp án đã chọn, đáp án đúng, giải thích, lọc câu sai), đánh dấu câu hỏi (nút đánh dấu khi luyện tập, thi thử và ở danh sách câu sai; mục Đánh dấu để xem lại và luyện tập lại các câu đã lưu), giao diện hai ngôn ngữ Việt/Anh: chọn ngôn ngữ hiển thị ngay ở trang chủ (đổi cả chữ trên giao diện lẫn nội dung câu hỏi), được nhớ sau khi thoát app, vẫn đổi nhanh được khi làm bài,
đồng hồ đếm ngược khi thi thử (90 giây/câu, 30 câu = 45 phút; hết giờ tự nộp), khóa thoát khi đang thi: chỉ ra khỏi bài thi được bằng cách nộp bài hoặc hết giờ, **quản lý ngân hàng câu hỏi (CRUD môn học và câu hỏi dạng JSON)** và **nhập câu hỏi tự động bằng AI từ Ảnh, PDF, TXT**.
Lưu ý: chữ do hệ thống Android tạo ra (ví dụ gợi ý của nút quay lại) vẫn theo ngôn ngữ của điện thoại.

## Cài đặt
```bash
flutter create . --platforms=android --project-name flutter_quiz_300
flutter pub get
```
Chạy `flutter create` khi chưa commit gì để `git diff` cho thấy nó có ghi đè tệp nào không.

## Chạy và kiểm thử
```bash
flutter run
flutter analyze
flutter test
```

## Chạy và sử dụng chức năng Nhập AI (Ảnh / PDF / TXT)

Chức năng này dùng kiến trúc **Backend Proxy** (FastAPI + Gemini API) để bảo mật khóa API: `GEMINI_API_KEY` chỉ lưu ở biến môi trường phía máy chủ, tuyệt đối không nhúng vào mã nguồn app Flutter để đảm bảo an toàn khi đẩy code lên GitHub.

### 1. Khởi chạy Backend FastAPI
1. Di chuyển vào thư mục `backend` và tạo file `.env` từ `.env.example` (đảm bảo `.env` nằm trong `.gitignore`):
   ```env
   GEMINI_API_KEY=your_gemini_api_key_here
   GEMINI_MODEL=gemini-3.5-flash-lite
   ```
2. Cài đặt thư viện và bật máy chủ cục bộ:
   ```bash
   cd backend
   pip install -r requirements.txt
   uvicorn main:app --host 0.0.0.0 --port 8000 --reload
   ```
3. Kiểm tra máy chủ hoạt động bằng lệnh `curl http://localhost:8000/health` (kết quả trả về `{"status":"ok"}`).

### 2. Cấu hình và sử dụng trên ứng dụng Flutter
1. Mở app Flutter -> vào **Cài đặt** -> mục **Máy chủ AI (Backend URL)**.
2. Nhập địa chỉ endpoint phù hợp với thiết bị chạy app rồi bấm **Lưu**:
    * **Android Emulator:** `http://10.0.2.2:8000/api/questions/import`
    * **Chrome / thiết bị cùng mạng LAN:** `http://localhost:8000/api/questions/import` (hoặc IP LAN của máy chạy server)
3. Quay về **Trang chủ**, bấm nút **Nhập AI** trong lưới chức năng chính:
    * Chọn tệp nguồn (`.jpg`, `.jpeg`, `.png`, `.webp`, `.pdf`, hoặc `.txt`).
    * Chọn lưu vào **Môn đã có** hoặc **Tạo môn mới** (nhập tên môn học).
    * Bấm **Phân tích & Lưu JSON**: AI sẽ trích xuất câu hỏi, tự giải đáp án nếu đề chưa có, bổ sung giải thích, dịch song ngữ Anh – Việt, phân loại chủ đề và lưu thẳng vào file `.json` của môn học.

## Dữ liệu lưu ở đâu
- Ngân hàng câu hỏi mặc định nằm trong `assets/data/questions.json` và được đồng bộ sang thư mục lưu trữ cục bộ của app (`subjects/*.json` trên Android/Desktop hoặc `SharedPreferences` trên Web) để hỗ trợ thêm/sửa/xóa môn học và câu hỏi mới.
- Các câu đã đánh dấu, tiến độ làm bài, lịch sử thi thử (tối đa 20 lần gần nhất), ngôn ngữ hiển thị và URL máy chủ AI lưu cục bộ bằng `shared_preferences`.

## Dùng AI
- **Hỗ trợ phát triển:** Claude & Gemini (dựng khung project, model/repository, giao diện, backend FastAPI tích hợp Gemini Structured Outputs). Hội thoại quan trọng lưu trong `docs/ai/`.
- **Tính năng trong app:** Tích hợp Gemini API qua máy chủ trung gian FastAPI để trích xuất, dịch song ngữ và tạo giải thích câu hỏi trắc nghiệm từ tài liệu.