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

> **Lưu ý quan trọng:**
> - **Sử dụng API cá nhân:** Tính năng AI yêu cầu người dùng tự chuẩn bị **Gemini API Key cá nhân** (lấy tại Google AI Studio) và cấu hình trong file `backend/.env`. Hệ thống dùng kiến trúc **Backend Proxy** (FastAPI + Gemini API) để giữ khóa API phía máy chủ cục bộ, tuyệt đối không nhúng key vào mã nguồn app Flutter hay đẩy lên GitHub.
> - **Phạm vi sử dụng giữa Máy tính và Điện thoại:**
>   - **Trên điện thoại (file `.apk`):** Mặc định dùng độc lập để ôn tập, thi thử, xem thống kê và làm lại câu sai với **ngân hàng câu hỏi có sẵn** (hoặc các bộ câu hỏi đã nhập trước đó) mà không cần bật máy tính.
>   - **Khi cần thêm/nhập câu hỏi mới bằng AI:** Bạn có thể bật Backend trên máy tính rồi nhập trực tiếp trên bản chạy máy tính (Emulator/Windows/Chrome), **hoặc** kết nối điện thoại với Backend trên máy tính qua cùng mạng Wi-Fi / deploy Backend lên server riêng theo hướng dẫn bên dưới.

### 1. Chuẩn bị và khởi chạy Backend FastAPI (trên máy tính)
1. Di chuyển vào thư mục `backend` và tạo file `.env` từ `.env.example` (đảm bảo `.env` đã nằm trong `.gitignore`):
   ```env
   GEMINI_API_KEY=your_personal_gemini_api_key_here
   GEMINI_MODEL=gemini-3.5-flash-lite
   ```
2. Cài đặt thư viện và bật máy chủ cục bộ:
   ```bash
   cd backend
   pip install -r requirements.txt
   uvicorn main:app --host 0.0.0.0 --port 8000 --reload
   ```
   *(Ngoài ra, có thể đóng gói `backend/main.py` thành file chạy độc lập `.exe` bằng `pyinstaller --onefile --name quiz_ai_server main.py` và đặt file `.env` cùng thư mục với file `.exe` để mở nhanh trên Windows mà không cần chạy lệnh Python.)*
3. Kiểm tra máy chủ hoạt động bằng cách mở trình duyệt hoặc chạy `curl http://localhost:8000/health` (kết quả trả về `{"status":"ok"}`).

### 2. Cấu hình và sử dụng trên ứng dụng Flutter

#### Trường hợp A: Chạy Backend và thêm câu hỏi ngay trên máy tính (khuyên dùng)
1. Chạy backend theo Bước 1 trên máy tính và chạy app Flutter (trên Android Emulator, Windows hoặc Chrome).
2. Vào **Cài đặt** -> mục **Máy chủ AI (Backend URL)**, nhập endpoint rồi bấm **Lưu**:
   - **Android Emulator:** `http://10.0.2.2:8000/api/questions/import`
   - **Windows / Chrome trên cùng máy:** `http://localhost:8000/api/questions/import`
3. Quay về **Trang chủ**, bấm **Nhập AI** -> chọn file (`.jpg`, `.jpeg`, `.png`, `.webp`, `.pdf`, `.txt`) -> chọn **Môn đã có** hoặc **Tạo môn mới** -> bấm **Phân tích & Lưu JSON**.

#### Trường hợp B: Dùng tính năng Nhập AI trực tiếp trên điện thoại thật (`.apk`)
Để điện thoại gọi được tính năng AI, backend cần được chạy và cho phép kết nối từ điện thoại theo 1 trong 2 cách:
1. **Chạy Backend trên máy tính qua cùng mạng Wi-Fi (LAN):**
   - Đảm bảo máy tính (đang chạy `uvicorn` hoặc file `.exe`) và điện thoại bắt **chung một mạng Wi-Fi** (hoặc điện thoại phát Wi-Fi cho máy tính).
   - Trên máy tính, mở Terminal/PowerShell gõ `ipconfig` (Windows) hoặc `ifconfig` (macOS/Linux) để lấy **địa chỉ IPv4 LAN** (ví dụ: `192.168.1.15`). Cho phép cổng `8000` qua tường lửa (Windows Firewall) nếu được hỏi.
   - Trên điện thoại, mở **Cài đặt** trong app -> **Máy chủ AI (Backend URL)** -> nhập:
     `http://192.168.1.15:8000/api/questions/import` *(thay bằng IP LAN máy tính của bạn)* -> bấm **Lưu**.
   - Lưu ý: Địa chỉ IP LAN có thể thay đổi khi đổi mạng Wi-Fi, khi đó cần cập nhật lại IP trong mục **Cài đặt**.
2. **Deploy Backend lên Cloud cá nhân (Render, Railway, Hugging Face Spaces...):**
   - Đưa thư mục `backend` lên dịch vụ hosting hỗ trợ Python/FastAPI và khai báo `GEMINI_API_KEY`, `GEMINI_MODEL` trong phần **Environment Variables** của server.
   - Dán URL HTTPS công khai (ví dụ `https://your-backend.onrender.com/api/questions/import`) vào mục **Máy chủ AI (Backend URL)** trên điện thoại để sử dụng mọi lúc qua Wi-Fi/4G mà không cần mở máy tính.

## Dữ liệu lưu ở đâu
- Ngân hàng câu hỏi mặc định nằm trong `assets/data/questions.json` và được đồng bộ sang thư mục lưu trữ cục bộ của app (`subjects/*.json` trên Android/Desktop hoặc `SharedPreferences` trên Web) để hỗ trợ thêm/sửa/xóa môn học và câu hỏi mới.
- Các câu đã đánh dấu, tiến độ làm bài, lịch sử thi thử (tối đa 20 lần gần nhất), ngôn ngữ hiển thị và URL máy chủ AI lưu cục bộ bằng `shared_preferences`.

## Dùng AI
- **Hỗ trợ phát triển:** Claude & Gemini (dựng khung project, model/repository, giao diện, backend FastAPI tích hợp Gemini Structured Outputs). Hội thoại quan trọng lưu trong `docs/ai/`.
- **Tính năng trong app:** Tích hợp Gemini API (sử dụng API Key cá nhân của người dùng) qua máy chủ trung gian FastAPI để trích xuất, dịch song ngữ và tạo giải thích câu hỏi trắc nghiệm từ tài liệu.