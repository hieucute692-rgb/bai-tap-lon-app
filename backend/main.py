import json
import os
import tempfile
from typing import Annotated

from dotenv import load_dotenv
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from google import genai
from google.genai import types
from pydantic import BaseModel, Field

load_dotenv()

GEMINI_API_KEY = os.environ.get("GEMINI_API_KEY", "").strip()
if not GEMINI_API_KEY:
    raise RuntimeError("Thiếu biến môi trường GEMINI_API_KEY")

GEMINI_MODEL = os.environ.get("GEMINI_MODEL", "gemini-2.5-flash").strip()

client = genai.Client(api_key=GEMINI_API_KEY)

app = FastAPI(title="Quiz AI Import Backend")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class QuizQuestionSchema(BaseModel):
    id: int = Field(description="Số thứ tự câu hỏi bắt đầu từ 1")
    block_id: int = Field(description="Mã chủ đề/khối kiến thức >= 1")
    block_name_vi: str = Field(description="Tên chủ đề/khối kiến thức bằng tiếng Việt")
    block_name_en: str = Field(description="Tên chủ đề/khối kiến thức bằng tiếng Anh")
    question_vi: str = Field(description="Nội dung câu hỏi tiếng Việt")
    question_en: str = Field(description="Nội dung câu hỏi tiếng Anh")
    options_vi: list[str] = Field(
        min_length=4,
        max_length=4,
        description="Danh sách đúng 4 lựa chọn bằng tiếng Việt",
    )
    options_en: list[str] = Field(
        min_length=4,
        max_length=4,
        description="Danh sách đúng 4 lựa chọn bằng tiếng Anh",
    )
    correct_index: int = Field(
        ge=0,
        le=3,
        description="Chỉ số đáp án đúng trong khoảng 0..3",
    )
    explanation_vi: str = Field(description="Giải thích đáp án đúng bằng tiếng Việt")
    explanation_en: str = Field(description="Giải thích đáp án đúng bằng tiếng Anh")


class QuizImportResponse(BaseModel):
    questions: list[QuizQuestionSchema]


ALLOWED_MEDIA_TYPES = {
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".png": "image/png",
    ".webp": "image/webp",
    ".pdf": "application/pdf",
    ".txt": "text/plain",
}


def _build_prompt(subject_name: str) -> str:
    return f"""
Bạn là trợ lý biên soạn ngân hàng câu hỏi trắc nghiệm song ngữ Anh - Việt cho môn "{subject_name}".
Hãy đọc kỹ tài liệu được cung cấp và thực hiện chính xác các yêu cầu sau:

1. Trích xuất toàn bộ câu hỏi trắc nghiệm (mỗi câu chuẩn hóa về đúng 4 lựa chọn).
2. Nếu câu hỏi đã có đáp án sẵn trong tài liệu thì giữ đúng đáp án đó; nếu chưa có đáp án thì tự giải và chọn đáp án chính xác nhất (`correct_index` từ 0 đến 3).
3. Bổ sung đầy đủ cả hai ngôn ngữ tiếng Việt (`*_vi`) và tiếng Anh (`*_en`) cho tên chủ đề/khối (`block_name_vi`, `block_name_en`), câu hỏi (`question_vi`, `question_en`), 4 lựa chọn (`options_vi`, `options_en`) và lời giải thích (`explanation_vi`, `explanation_en`).
4. Tự phân loại chủ đề/khối kiến thức (`block_id` và `block_name_vi` / `block_name_en`) nếu tài liệu không ghi sẵn.
5. Viết giải thích rõ ràng, ngắn gọn, dễ hiểu cho đáp án đúng.
""".strip()


@app.get("/health")
def health_check() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/api/questions/import", response_model=QuizImportResponse)
async def import_questions(
    file: Annotated[UploadFile, File(...)],
    subject_name: Annotated[str, Form()] = "Tổng hợp",
) -> QuizImportResponse:
    filename = (file.filename or "").strip()
    ext = os.path.splitext(filename)[1].lower()
    if ext not in ALLOWED_MEDIA_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Định dạng file không hỗ trợ ({ext}). Chỉ nhận: {', '.join(ALLOWED_MEDIA_TYPES.keys())}",
        )

    raw_bytes = await file.read()
    if not raw_bytes:
        raise HTTPException(status_code=400, detail="File tải lên rỗng")

    prompt = _build_prompt(subject_name.strip() or "Tổng hợp")
    uploaded_file = None
    temp_path: str | None = None

    try:
        if ext == ".txt":
            text_content = raw_bytes.decode("utf-8", errors="replace")
            contents: list[object] = [f"Nội dung file {filename}:\n{text_content}", prompt]
        else:
            with tempfile.NamedTemporaryFile(delete=False, suffix=ext) as tmp:
                tmp.write(raw_bytes)
                temp_path = tmp.name

            uploaded_file = client.files.upload(
                file=temp_path,
                config=types.UploadFileConfig(mime_type=ALLOWED_MEDIA_TYPES[ext]),
            )
            contents = [uploaded_file, prompt]

        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=contents,
            config=types.GenerateContentConfig(
                response_mime_type="application/json",
                response_schema=QuizImportResponse,
                temperature=0.2,
            ),
        )

        if not response.text:
            raise HTTPException(status_code=502, detail="Gemini không trả về nội dung")

        parsed = json.loads(response.text)
        return QuizImportResponse.model_validate(parsed)

    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Lỗi xử lý AI: {exc}") from exc
    finally:
        if uploaded_file is not None:
            try:
                client.files.delete(name=uploaded_file.name)
            except Exception:
                pass
        if temp_path and os.path.exists(temp_path):
            try:
                os.remove(temp_path)
            except Exception:
                pass