# PRD-06: WebRTC Video Session & Feedback

**Phase:** 4  
**Priority:** P0  
**Status:** Draft

---

## 1. Overview

Buổi phỏng vấn được thực hiện trực tiếp trong nền tảng thông qua WebRTC P2P. MVP ưu tiên phòng video ổn định và feedback thủ công từ Interviewer. Recording/transcript là v1.1 hoặc optional trong MVP, không được chặn luồng submit feedback và hoàn tất booking.

---

## 2. User Stories

| ID | Actor | Story | Priority |
|----|-------|-------|----------|
| US-01 | Candidate | Tôi muốn tham gia phòng phỏng vấn video trong ứng dụng | P0 |
| US-02 | Interviewer | Tôi muốn tham gia phòng và thấy video/audio của Candidate | P0 |
| US-03 | Both | Tôi muốn bật/tắt camera và micro trong phòng | P0 |
| US-04 | Interviewer | Tôi muốn chia sẻ màn hình để giải thích vấn đề | P1 |
| US-05 | Both | Tôi muốn xem transcript real-time của cuộc trò chuyện | P2 |
| US-06 | Candidate | Tôi muốn nhận transcript đầy đủ sau buổi phỏng vấn | P0 |
| US-07 | Interviewer | Tôi muốn ghi chú trong lúc phỏng vấn | P1 |
| US-08 | Interviewer | Tôi muốn gửi feedback sau session, kể cả khi transcript chưa có hoặc xử lý lỗi | P0 |
| US-09 | Candidate | Tôi muốn xem feedback kèm transcript highlight từ Interviewer | P0 |
| US-10 | Both | Tôi muốn kiểm tra camera, micro, network và timezone trước khi vào phòng | P0 |

---

## 3. Functional Requirements

### 3.1 Room Access & Lifecycle

- **FR-01:** Mỗi Booking được gán 1 `meetingRoomId` (UUID) khi status → CONFIRMED.
- **FR-02:** Chỉ Candidate và Interviewer của booking đó mới có thể vào phòng (kiểm tra JWT + bookingId).
- **FR-03:** Phòng có thể mở sớm nhất **15 phút** trước giờ bắt đầu booking.
- **FR-04:** Nếu 1 trong 2 chưa vào sau 15 phút kể từ giờ bắt đầu → hệ thống gửi reminder email và push notification.
- **FR-05:** Session bắt đầu (`startedAt`) khi cả 2 người đã vào phòng và WebRTC connection established.
- **FR-06:** Khi một bên kết thúc phòng (click "End Session") → cả 2 bên được disconnect, session đóng.
- **FR-07:** Khi session bắt đầu, Booking → `IN_PROGRESS`.
- **FR-08:** Sau khi session kết thúc, Booking → `AWAITING_FEEDBACK`; recording/transcript post-processing chạy async nếu được bật.
- **FR-09:** Nếu một bên không join sau 15 phút từ giờ bắt đầu, hệ thống tạo no-show evidence để PRD-03 xử lý `NO_SHOW`.

### 3.2 Pre-Session Checklist

- **FR-10:** Trước khi vào phòng, user thấy checklist kiểm tra camera, micro, network và timezone.
- **FR-11:** Checklist hiển thị giờ bắt đầu/kết thúc theo timezone local và timezone của bên còn lại.
- **FR-12:** User có thể tiếp tục vào phòng dù network check cảnh báo, nhưng warning được hiển thị rõ.

### 3.3 WebRTC P2P Connection

- **FR-13:** Dùng browser WebRTC API (RTCPeerConnection) với Socket.IO làm signaling server.
- **FR-14:** Signaling flow:
  1. Peer A join room → socket event `join-room`
  2. Server thông báo cho Peer B
  3. Peer A tạo Offer → gửi qua socket
  4. Peer B nhận Offer → tạo Answer → gửi lại
  5. ICE candidates trao đổi qua socket
  6. P2P connection established
- **FR-15:** STUN server: dùng Google public STUN (`stun:stun.l.google.com:19302`) cho MVP.
- **FR-16:** Fallback: nếu P2P thất bại sau 30 giây → hiển thị lỗi "Không thể kết nối, vui lòng refresh" (TURN server cho production v2).

### 3.4 In-Room Controls

- **FR-17:** Controls toolbar: Toggle Camera | Toggle Mic | Share Screen | End Session | Chat (text).
- **FR-18:** Hiển thị trạng thái: đang kết nối / đã kết nối / đã mất kết nối.
- **FR-19:** Hiển thị thời gian còn lại của session (countdown từ thời gian kết thúc booking).
- **FR-20:** Cảnh báo khi còn **5 phút** (toast notification).
- **FR-21:** Interviewer có panel bên phải để ghi quick notes trong lúc phỏng vấn (lưu local state, gửi lên server khi session kết thúc).

### 3.5 Recording (Optional v1.1)

- **FR-22:** Client-side recording sử dụng `MediaRecorder API` trên browser của **Interviewer**.
- **FR-23:** Recording ghi composite stream: video Candidate + audio cả 2 (dùng AudioContext để mix streams).
- **FR-24:** Chunked upload: mỗi 30 giây upload 1 chunk lên server (endpoint dành riêng), tránh mất data nếu mất mạng.
- **FR-25:** Sau khi session kết thúc, Interviewer browser upload chunk cuối cùng + signal `recording-complete`.
- **FR-26:** Backend nhận các chunks → ghép thành file video hoàn chỉnh → lưu vào S3/Cloudinary (private).
- **FR-27:** URL recording chỉ accessible qua signed URL, expire sau 24h.
- **FR-28:** Nếu recording fail, Interviewer vẫn có thể submit feedback thủ công.

### 3.6 Transcript (Optional v1.1)

- **FR-29:** Sau khi recording đã được ghép → chạy STT async (không block response).
- **FR-30:** Dùng **Google Speech-to-Text** hoặc **OpenAI Whisper API** với speaker diarization (phân biệt giọng nói).
- **FR-31:** Transcript format:
  ```json
  [
    { "speaker": "interviewer", "text": "Hãy tự giới thiệu về bản thân bạn.", "startMs": 0, "endMs": 5200 },
    { "speaker": "candidate", "text": "Xin chào, tôi là Nguyễn Văn A...", "startMs": 5500, "endMs": 12000 }
  ]
  ```
- **FR-32:** Khi transcript ready → cập nhật `InterviewSession.isTranscriptReady = true` → thông báo cho Interviewer qua email và in-app.
- **FR-33:** Nếu STT thất bại → ghi log lỗi, admin thấy trong dashboard, có thể trigger retry thủ công; feedback thủ công vẫn hoạt động.

### 3.7 Feedback Flow

- **FR-34:** Sau khi booking ở trạng thái `AWAITING_FEEDBACK`, Interviewer vào `/interviewer/sessions/:sessionId/feedback`.
- **FR-35:** UI hiển thị candidate context, interviewer notes, transcript nếu có, và form feedback.
- **FR-36:** Nếu transcript có sẵn, Interviewer có thể **highlight đoạn transcript** và thêm comment.
- **FR-37:** Form feedback chính gồm:
  - Điểm mạnh (textarea)
  - Điểm cần cải thiện (textarea)
  - Lời khuyên cụ thể (textarea)
  - Rating tổng quan: 1–5 sao (khác với review do Candidate đánh giá)
- **FR-38:** Interviewer có thể dùng quick feedback templates để điền nhanh các phần feedback.
- **FR-39:** Sau khi Interviewer submit feedback → Booking → `COMPLETED` → trigger commission engine (PRD-05).
- **FR-40:** Candidate nhận email thông báo feedback đã có, vào `/candidate/sessions/:sessionId` để xem.
- **FR-41:** Candidate thấy feedback tổng quan; transcript/highlights chỉ hiển thị nếu đã được xử lý thành công.

---

## 4. Non-Functional Requirements

- **NFR-01:** Recording chunks phải được upload qua presigned URL (S3) trực tiếp từ browser, tránh đi qua backend (giảm tải server).
- **NFR-02:** Transcript job chạy async, không ảnh hưởng response time của API.
- **NFR-03:** Recording file phải được private (không có public URL), access qua signed URL expire 24h.
- **NFR-04:** Tối thiểu 720p video quality cho recording.
- **NFR-05:** Signaling server (Socket.IO) phải support horizontal scaling (dùng Redis adapter).

---

## 5. API Endpoints

```
GET   /sessions/:roomId/token          → verify + trả token để join room
POST  /sessions/:roomId/start          → đánh dấu session bắt đầu
POST  /sessions/:roomId/end            → kết thúc session
POST  /sessions/:roomId/chunks         → upload recording chunk (multipart)
POST  /sessions/:roomId/recording-done → signal hoàn tất upload
GET   /sessions/:sessionId/transcript  → lấy transcript (Candidate & Interviewer)
POST  /sessions/:sessionId/feedback    → Interviewer submit feedback
GET   /sessions/:sessionId/feedback    → Candidate xem feedback
PUT   /sessions/:sessionId/feedback    → Interviewer update feedback (trước 24h)
POST  /sessions/:sessionId/report      → Candidate/Interviewer report session

Admin:
GET   /admin/sessions                  → danh sách sessions
GET   /admin/sessions/:id              → chi tiết + trạng thái transcript
POST  /admin/sessions/:id/retry-stt    → retry STT nếu thất bại
```

Socket.IO Events:
```
join-room         → Client gửi khi vào phòng
user-joined       → Server broadcast khi có peer mới
offer             → Client gửi SDP offer
answer            → Client gửi SDP answer
ice-candidate     → Client gửi ICE candidate
user-left         → Server broadcast khi peer out
session-ended     → Server broadcast khi host end session
```

---

## 6. Data Model

```prisma
InterviewSession {
  id, bookingId @unique
  roomId: String @unique
  startedAt: DateTime?
  endedAt: DateTime?
  durationSecs: Int?
  recordingStorageKey: String?     // S3 object key
  recordingUrl: String?            // generated signed URL (cached)
  transcript: Json?                // array of transcript segments
  transcriptHighlights: Json?      // array of { segmentIndex, comment, createdBy }
  isTranscriptReady: Boolean @default(false)
  sttStatus: SttStatus @default(PENDING)
  interviewerNotes: String?        // quick notes trong lúc phỏng vấn
  feedback: SessionFeedback?
  createdAt: DateTime
}

SessionFeedback {
  id, sessionId @unique
  strengths: String
  improvements: String
  advice: String?
  interviewerRating: Int            // 1-5 (đánh giá của Interviewer về candidate)
  submittedAt: DateTime
  updatedAt: DateTime
}

RecordingChunk {
  id, sessionId
  chunkIndex: Int
  storageKey: String
  uploadedAt: DateTime
  @@unique([sessionId, chunkIndex])
}

SessionReport {
  id, sessionId, bookingId
  reporterId: String
  reporterRole: String              // CANDIDATE | INTERVIEWER
  reason: String
  description: String?
  status: String                    // OPEN | RESOLVED | DISMISSED
  resolvedBy: String?
  resolvedAt: DateTime?
  resolutionNote: String?
  createdAt: DateTime
}

enum SttStatus { PENDING PROCESSING COMPLETED FAILED }
```

---

## 7. Business Rules

| Rule | Chi tiết |
|------|---------|
| BR-01 | Chỉ Candidate và Interviewer của booking mới được join phòng |
| BR-02 | Phòng mở sớm nhất 15 phút trước giờ bắt đầu |
| BR-03 | Booking → AWAITING_FEEDBACK sau khi session end; Booking → COMPLETED chỉ sau khi Interviewer submit feedback |
| BR-04 | Commission chỉ được tính sau khi Booking → COMPLETED |
| BR-05 | Interviewer có thể update feedback trong 24h sau khi submit |
| BR-06 | Transcript chỉ visible cho Candidate và Interviewer liên quan, không public |
| BR-07 | Nếu một bên mất kết nối > 5 phút, session tự động kết thúc |
| BR-08 | Recording phải được xoá khỏi storage sau 90 ngày (data retention policy) |
| BR-09 | Recording/transcript failure không được chặn feedback hoặc completion |

---

## 8. UI/UX Requirements

- Video room: full-screen layout, video lớn (remote peer) + PiP nhỏ (local).
- Pre-session checklist: camera, mic, network, timezone, nút join room.
- Controls: thanh bottom, transparent background, tự động ẩn sau 3 giây inaction.
- Transcript panel: collapsible sidebar bên phải, realtime scroll khi transcript update.
- Feedback page: form feedback là phần chính; transcript/highlight là panel bổ sung nếu có.
- Candidate view: feedback luôn hiển thị; transcript hiện thị với màu khác nhau cho 2 speaker nếu có.

---

## 9. Acceptance Criteria

- [ ] Cả 2 người join phòng → thấy video và nghe audio của nhau trong < 3 giây
- [ ] Toggle mic/camera → phía bên kia cập nhật ngay lập tức
- [ ] Session kết thúc → Booking chuyển `AWAITING_FEEDBACK`
- [ ] Recording/transcript fail → Interviewer vẫn submit feedback được
- [ ] STT xử lý xong → Interviewer nhận notification "Transcript đã sẵn sàng"
- [ ] Interviewer submit feedback → Booking chuyển `COMPLETED`, Candidate nhận email
- [ ] Candidate xem transcript → thấy đúng phân chia theo speaker
- [ ] Candidate xem feedback → thấy đúng highlights của Interviewer trên transcript
- [ ] Người không có booking → join room bằng roomId thất bại, nhận lỗi 403
- [ ] Mất mạng trong lúc phỏng vấn > 5 phút → session tự động kết thúc, ghi nhận duration
