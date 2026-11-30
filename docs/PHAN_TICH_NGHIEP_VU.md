# Phân tích nghiệp vụ: Hệ thống quản lý bãi giữ xe thông minh

**Học phần:** INT4211 · **Đề:** 8 · **Nhóm:** 4 người  
**Backend đã triển khai:** _(điền URL Render sau khi deploy)_ (thử nhanh: `/health`)

Tài liệu này mô tả toàn bộ cách hệ thống hoạt động: ai dùng, dùng để làm gì, dữ liệu lưu như thế nào, và từng thao tác diễn ra ra sao. Sơ đồ gốc và bản đặc tả đầy đủ nằm trong thư mục `docs/`.

| Thành viên | MSSV | Phụ trách |
|---|---|---|
| Tô Nhật Duy (trưởng nhóm) | 241A010130 | Backend Node.js, triển khai Render, tích hợp API |
| Bùi Quang Long | 241A010085 | Cơ sở dữ liệu, ERD, dữ liệu mẫu |
| Nguyễn Văn Thắng | 231A310260 | App Admin (Android, Java + XML) |
| Nguyễn Quốc Long | 241A010725 | App Khách (Flutter, Dart) |

---

## 1. Bối cảnh và mục tiêu

Chung cư và tòa nhà văn phòng ở TP.HCM thường xuyên quá tải chỗ để xe. Vấn đề nổi bật:

1. **Khách không biết còn chỗ hay không** trước khi lái xe tới.
2. **Nhân viên ghi tay** số vào/ra → dễ nhầm, không có lịch sử.
3. **Chủ bãi không có báo cáo** doanh thu theo ngày, không biết giờ nào đông.
4. **Vé tháng dùng thẻ giấy** dễ làm giả, không kiểm soát được.

Hệ thống này giải quyết bằng cách:
- Khách xem chỗ trống **trực tiếp trên điện thoại**, đặt chỗ trước khi tới.
- Nhân viên **quét mã QR** khi xe vào/ra, hệ thống tự tính tiền.
- Admin xem **báo cáo doanh thu** theo ngày và theo bãi xe.

---

## 2. Những người dùng hệ thống (Tác nhân)

Hệ thống có **3 loại người dùng**:

| Loại | Dùng app nào | Làm gì |
|---|---|---|
| **Khách gửi xe** | Flutter (điện thoại) | Xem bãi xe, đặt chỗ, hiển thị QR, đăng ký vé tháng |
| **Nhân viên bãi** | Android (máy tính bảng hoặc điện thoại) | Quét QR khi xe vào/ra, duyệt vé tháng |
| **Quản trị (Admin)** | Android | Quản lý bãi xe, xem báo cáo doanh thu, quản lý nhân viên |

---

## 3. Sơ đồ Use Case (Ai làm gì)

```
┌─────────────────────────────────────────────────────────────────────┐
│              HỆ THỐNG QUẢN LÝ BÃI GIỮ XE THÔNG MINH                │
│                                                                      │
│  ╔══════════════════════════════╗                                    │
│  ║  NHÓM: TÀI KHOẢN            ║                                    │
│  ║  UC01 - Đăng ký tài khoản   ║ ◄── Khách                          │
│  ║  UC02 - Đăng nhập           ║ ◄── Khách, Nhân viên, Admin        │
│  ║  UC03 - Xem thông tin cá nhân║ ◄── Khách, Nhân viên, Admin       │
│  ╚══════════════════════════════╝                                    │
│                                                                      │
│  ╔══════════════════════════════╗                                    │
│  ║  NHÓM: XE CÁ NHÂN           ║                                    │
│  ║  UC04 - Thêm xe của mình    ║ ◄── Khách                          │
│  ║  UC05 - Xem danh sách xe    ║ ◄── Khách                          │
│  ║  UC06 - Xóa xe              ║ ◄── Khách                          │
│  ╚══════════════════════════════╝                                    │
│                                                                      │
│  ╔══════════════════════════════╗                                    │
│  ║  NHÓM: GỬI XE               ║                                    │
│  ║  UC07 - Xem bãi xe gần nhất ║ ◄── Khách                          │
│  ║  UC08 - Xem chỗ trống       ║ ◄── Khách                          │
│  ║  UC09 - Đặt chỗ trước       ║ ◄── Khách                          │
│  ║  UC10 - Hủy đặt chỗ        ║ ◄── Khách                          │
│  ║  UC11 - Hiển thị mã QR      ║ ◄── Khách                          │
│  ║  UC12 - Xem lịch sử gửi xe  ║ ◄── Khách                          │
│  ╚══════════════════════════════╝                                    │
│                                                                      │
│  ╔══════════════════════════════╗                                    │
│  ║  NHÓM: VÉ THÁNG             ║                                    │
│  ║  UC13 - Đăng ký vé tháng    ║ ◄── Khách                          │
│  ║  UC14 - Duyệt vé tháng      ║ ◄── Nhân viên                      │
│  ║  UC15 - Xem vé sắp hết hạn  ║ ◄── Khách                          │
│  ╚══════════════════════════════╝                                    │
│                                                                      │
│  ╔══════════════════════════════╗                                    │
│  ║  NHÓM: NHÂN VIÊN            ║                                    │
│  ║  UC16 - Quét QR xe vào bãi  ║ ◄── Nhân viên                      │
│  ║  UC17 - Quét QR xe ra bãi   ║ ◄── Nhân viên                      │
│  ║  UC18 - Xem xe đang trong bãi║ ◄── Nhân viên                     │
│  ║  UC19 - Tra cứu theo biển số ║ ◄── Nhân viên                     │
│  ╚══════════════════════════════╝                                    │
│                                                                      │
│  ╔══════════════════════════════╗                                    │
│  ║  NHÓM: QUẢN TRỊ             ║                                    │
│  ║  UC20 - Quản lý bãi xe      ║ ◄── Admin                          │
│  ║  UC21 - Xem báo cáo doanh thu║ ◄── Admin                         │
│  ║  UC22 - Xem tổng quan hôm nay║ ◄── Admin                         │
│  ║  UC23 - Quản lý tài khoản   ║ ◄── Admin                          │
│  ╚══════════════════════════════╝                                    │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 4. Mô tả chi tiết 6 use case quan trọng nhất

### UC09 — Đặt chỗ trước

| Mục | Nội dung |
|---|---|
| **Ai làm** | Khách gửi xe |
| **Mục đích** | Giữ một chỗ đỗ cụ thể trước khi lái xe tới |
| **Điều kiện** | Đã đăng nhập, đã thêm xe vào tài khoản |
| **Luồng chính** | 1. Khách mở app, chọn bãi xe → 2. Chọn loại xe → 3. Nhấn "Đặt chỗ" → 4. Hệ thống kiểm tra còn chỗ không → 5. Nếu có, tạo đặt chỗ, chỗ đó chuyển thành "đã đặt" → 6. Hiện thông báo thành công |
| **Luồng lỗi** | Hết chỗ: báo "Bãi xe đã đầy, vui lòng thử bãi khác" |
| **Lưu ý** | Hệ thống kiểm tra chỗ trống ở server, không phải trên app → tránh 2 người đặt cùng 1 chỗ |

---

### UC16 — Quét QR xe vào bãi

| Mục | Nội dung |
|---|---|
| **Ai làm** | Nhân viên bãi |
| **Mục đích** | Ghi nhận xe vào bãi, xác định chỗ đỗ |
| **Điều kiện** | Nhân viên đã đăng nhập |
| **Luồng chính** | 1. Khách mở app hiển thị mã QR → 2. Nhân viên dùng app Android quét → 3. Hệ thống tìm xe theo mã QR → 4. Tự động tìm chỗ trống phù hợp → 5. Tạo lượt gửi, ghi giờ vào → 6. Chỗ đỗ chuyển thành "đang dùng" |
| **Luồng lỗi** | QR không hợp lệ: báo lỗi. Xe đang trong bãi rồi: báo "Xe này chưa ra" |

---

### UC17 — Quét QR xe ra bãi

| Mục | Nội dung |
|---|---|
| **Ai làm** | Nhân viên bãi |
| **Mục đích** | Ghi nhận xe ra, tính tiền tự động |
| **Điều kiện** | Xe đang trong bãi (có lượt gửi đang diễn ra) |
| **Luồng chính** | 1. Nhân viên quét QR → 2. Hệ thống tìm lượt gửi → 3. Tính tiền = số giờ × giá (server tự tính) → 4. Nếu có vé tháng còn hiệu lực → miễn phí → 5. Nhân viên thu tiền, bấm xác nhận → 6. Chỗ đỗ trở về "trống" |
| **Quy tắc tính tiền** | Làm tròn lên theo giờ, tối thiểu 1 giờ. Tối đa = giá cả ngày. Mọi tính toán ở server, app chỉ hiển thị |

---

### UC08 — Xem chỗ trống (Điểm nhấn kỹ thuật)

| Mục | Nội dung |
|---|---|
| **Ai làm** | Khách gửi xe |
| **Mục đích** | Biết bãi xe có chỗ hay không trước khi lái xe tới |
| **Luồng chính** | 1. Mở app → 2. Danh sách bãi xe hiện ngay số chỗ trống → 3. Nhấn vào bãi để xem chi tiết từng khu |
| **Điểm đặc biệt** | Số chỗ trống **được tính từ dữ liệu thực tế** (tổng chỗ - đang gửi - đã đặt), không lưu riêng → luôn chính xác |

---

### UC13 — Đăng ký vé tháng

| Mục | Nội dung |
|---|---|
| **Ai làm** | Khách gửi xe |
| **Mục đích** | Đăng ký gửi xe theo tháng, không tính tiền từng lượt |
| **Luồng chính** | 1. Chọn xe → chọn bãi → chọn thời hạn → 2. Xem giá → xác nhận → 3. Hệ thống tạo vé tháng trạng thái "chờ duyệt" → 4. Nhân viên duyệt → 5. Từ đó xe ra vào miễn phí |

---

### UC21 — Xem báo cáo doanh thu

| Mục | Nội dung |
|---|---|
| **Ai làm** | Quản trị (Admin) |
| **Mục đích** | Nắm được doanh thu từng ngày, giờ cao điểm |
| **Luồng chính** | 1. Mở màn hình báo cáo → 2. Chọn khoảng thời gian → 3. Xem biểu đồ cột doanh thu theo ngày → 4. Xem bảng chi tiết từng lượt |

---

## 5. Sơ đồ cơ sở dữ liệu (ERD)

### Quan hệ giữa các bảng

```
vai_tro
  │ (1 vai trò có nhiều người dùng)
  │ 1 ──────────────────────── N
  ▼
nguoi_dung ─────────────────────── N
  │ (1 người có nhiều xe)          │
  │ 1 ─── N                        │
  ▼                                │
 xe                                │
  │ (1 xe có nhiều lượt gửi)       │
  │ 1 ─── N                        │
  │                                │
  │ ┌──────── dat_cho ─────────────┘
  │ │   (đặt chỗ trước)
  │ │
  │ └──────── luot_gui ───── cho_do ──── bai_xe
  │           (vào/ra bãi)   (từng chỗ)   (bãi xe)
  │                                         │
  │                              bang_gia ──┘
  │                              (giá xe máy / ô tô)
  │
  └────────── ve_thang ──── bai_xe
              (vé tháng)

thanh_toan ──► luot_gui  (thanh toán lượt gửi)
           └─► ve_thang  (thanh toán vé tháng)
```

### Mô tả 10 bảng

| Bảng | Lưu gì | Cột quan trọng |
|---|---|---|
| `vai_tro` | 3 vai trò: admin, nhân viên, khách | `ten` |
| `nguoi_dung` | Tài khoản người dùng | `ten_dang_nhap`, `mat_khau_hash`, `vai_tro_id` |
| `xe` | Xe của từng khách | `bien_so`, `loai_xe` (xe_may / o_to), `nguoi_dung_id` |
| `bai_xe` | Thông tin từng bãi xe | `ten`, `dia_chi`, `trang_thai` |
| `cho_do` | Từng chỗ đỗ trong bãi | `ma_cho` (M01, O01...), `loai_xe`, `trang_thai` |
| `bang_gia` | Giá gửi xe theo bãi, theo loại xe | `gia_theo_gio`, `gia_toi_da_ngay`, `gia_ve_thang` |
| `dat_cho` | Đặt chỗ trước của khách | `bat_dau`, `het_han`, `trang_thai` |
| `luot_gui` | Mỗi lần xe vào/ra bãi | `gio_vao`, `gio_ra`, `so_tien`, `trang_thai` |
| `ve_thang` | Vé tháng của xe | `ngay_bat_dau`, `ngay_het_han`, `trang_thai` |
| `thanh_toan` | Ghi nhận tiền thu | `so_tien`, `phuong_thuc`, `luot_gui_id` hoặc `ve_thang_id` |

### Chi tiết các trạng thái quan trọng

**Chỗ đỗ** (`cho_do.trang_thai`):
```
trong ──► da_dat  (khách đặt trước)
      └─► dang_dung (xe đang đỗ)
      └─► bao_tri (đang sửa chữa)

da_dat ──► dang_dung (khi xe vào)
       └─► trong (khi hủy đặt)

dang_dung ──► trong (khi xe ra)
```

**Lượt gửi** (`luot_gui.trang_thai`):
```
dang_gui (xe trong bãi, gio_ra = NULL)
   │
   ▼
da_ra (xe đã ra, có gio_ra và so_tien)
```

**Vé tháng** (`ve_thang.trang_thai`):
```
hieu_luc ──► het_han (hết ngày)
         └─► da_huy (hủy giữa chừng)
```

---

## 6. Quy tắc tính tiền

Toàn bộ tính tiền **bắt buộc làm ở server**, app chỉ hiển thị kết quả.

```
Ví dụ bảng giá bãi xe Nguyễn Huệ:
  Xe máy: 5.000đ/giờ, tối đa 30.000đ/ngày
  Ô tô:  20.000đ/giờ, tối đa 120.000đ/ngày

Cách tính:
  Bước 1: Tính số giờ = (giờ ra - giờ vào), làm tròn LÊN, tối thiểu 1 giờ
  Bước 2: Mỗi 24 giờ = gia_toi_da_ngay (không tính theo giờ nữa)
  Bước 3: Phần lẻ dưới 24 giờ = số giờ × gia_theo_gio,
           nhưng không vượt gia_toi_da_ngay

Ví dụ thực tế:
  Gửi 30 phút → làm tròn lên 1 giờ → 5.000đ
  Gửi 2 tiếng 15 phút → làm tròn lên 3 giờ → 15.000đ
  Gửi 7 tiếng → 35.000đ nhưng bị giới hạn → 30.000đ
  Gửi 25 tiếng → 30.000đ (1 ngày) + 5.000đ (1 giờ lẻ) = 35.000đ

Trường hợp đặc biệt:
  Xe có vé tháng còn hiệu lực tại bãi đó → miễn phí (so_tien = 0)
```

---

## 7. Danh sách API

| # | Phương thức | Đường dẫn | Quyền | Chức năng |
|---|---|---|---|---|
| 1 | GET | `/` | Không cần | Kiểm tra server còn sống |
| 2 | POST | `/api/auth/register` | Không cần | Đăng ký tài khoản mới |
| 3 | POST | `/api/auth/login` | Không cần | Đăng nhập, lấy token |
| 4 | GET | `/api/auth/me` | Đã đăng nhập | Xem thông tin tài khoản |
| 5 | GET | `/api/bai-xe` | Đã đăng nhập | Danh sách bãi kèm chỗ trống |
| 6 | GET | `/api/xe` | Đã đăng nhập | Danh sách xe của mình |
| 7 | POST | `/api/xe` | Đã đăng nhập | Thêm xe mới |
| 8 | DELETE | `/api/xe/:id` | Đã đăng nhập | Xóa xe |
| 9 | GET | `/api/dat-cho` | Đã đăng nhập | Danh sách đặt chỗ của mình |
| 10 | POST | `/api/dat-cho` | Đã đăng nhập | Đặt chỗ trước |
| 11 | DELETE | `/api/dat-cho/:id` | Đã đăng nhập | Hủy đặt chỗ |
| 12 | GET | `/api/luot-gui` | Nhân viên+ | Danh sách xe trong bãi |
| 13 | POST | `/api/luot-gui/vao` | Nhân viên+ | Ghi nhận xe vào (quét QR) |
| 14 | POST | `/api/luot-gui/:id/ra` | Nhân viên+ | Ghi nhận xe ra, tính tiền |
| 15 | GET | `/api/ve-thang` | Đã đăng nhập | Vé tháng của mình |
| 16 | POST | `/api/ve-thang` | Đã đăng nhập | Đăng ký vé tháng |
| 17 | PATCH | `/api/ve-thang/:id/duyet` | Nhân viên+ | Duyệt vé tháng |
| 18 | GET | `/api/thong-ke/tong-quan` | Admin | Tổng quan hôm nay |
| 19 | GET | `/api/thong-ke/doanh-thu` | Admin | Doanh thu 7 ngày |

---

## 8. Màn hình các app

### App Admin (Android)

| # | Màn hình | Chức năng chính |
|---|---|---|
| 1 | Đăng nhập | Nhập tài khoản, lưu token |
| 2 | Dashboard | Số chỗ trống, xe đang gửi, doanh thu hôm nay |
| 3 | Quét QR vào | Mở camera, quét mã, ghi nhận xe vào |
| 4 | Quét QR ra | Quét mã, hiện số tiền, xác nhận thu tiền |
| 5 | Danh sách xe trong bãi | RecyclerView, lọc theo biển số |
| 6 | Duyệt vé tháng | RecyclerView, nút duyệt / từ chối |
| 7 | Báo cáo doanh thu | Biểu đồ cột 7 ngày (MPAndroidChart) |

### App Client (Flutter)

| # | Màn hình | Chức năng chính |
|---|---|---|
| 1 | Đăng nhập / Đăng ký | Form, lưu token |
| 2 | Danh sách bãi xe | ListView, hiện chỗ trống real-time |
| 3 | Chi tiết bãi xe | Xem từng khu, đặt chỗ |
| 4 | Mã QR của tôi | Hiển thị QR để nhân viên quét |
| 5 | Xe của tôi | Thêm/xóa xe, chọn xe khi đặt |
| 6 | Vé tháng | Đăng ký, xem trạng thái, cảnh báo sắp hết hạn |
| 7 | Lịch sử gửi xe | ListView lịch sử, xem tiền từng lượt |

---

## 9. Phần đặc biệt của đề (Điểm nhấn kỹ thuật)

Giảng viên sẽ hỏi kỹ 2 phần này khi bảo vệ:

### Phần 1 — Tính chỗ trống từ dữ liệu

Thay vì lưu một cột `so_cho_trong` và cộng trừ thủ công (dễ sai), hệ thống **đếm trực tiếp từ dữ liệu**:

```sql
-- Chỗ trống = Tổng chỗ - Đang gửi - Đã đặt trước
SELECT
  bx.ten,
  COUNT(cd.id)                                              AS tong_cho,
  COUNT(cd.id) FILTER (WHERE cd.trang_thai = 'trong')      AS cho_trong,
  COUNT(cd.id) FILTER (WHERE cd.trang_thai = 'dang_dung')  AS dang_gui,
  COUNT(cd.id) FILTER (WHERE cd.trang_thai = 'da_dat')     AS da_dat
FROM bai_xe bx
LEFT JOIN cho_do cd ON cd.bai_xe_id = bx.id
GROUP BY bx.id, bx.ten;
```

**Tại sao làm vậy?** Vì nếu 2 người đặt chỗ cùng lúc mà đếm theo cột riêng → cả 2 đều thấy "còn chỗ" → cả 2 cùng đặt được → chỗ bị đặt trùng. Đếm từ dữ liệu kết hợp với `FOR UPDATE` tránh được điều này.

### Phần 2 — Tính tiền ở server

```
Sai: App tính tiền rồi gửi lên → khách có thể sửa số tiền trong request
Đúng: App chỉ gửi "xe ra rồi" → server tự tính → trả số tiền về app

Chứng minh: Dùng Postman gửi request xe ra với số tiền = 0
            → Server phớt lờ, tự tính lại theo biểu giá → đúng
```

---

## 10. Tự đánh giá mức độ hoàn thành

| Hạng mục | Mức độ | Ghi chú |
|---|---|---|
| Backend + Database | 85% | Đủ 10 bảng, JWT, transaction, deploy Render |
| App Admin Android | 30% | Đang xây dựng màn hình đăng nhập + dashboard |
| App Flutter | 60% | Có cấu trúc, đang kết nối API thật |
| Báo cáo + tài liệu | 70% | Tài liệu này + api.md |
| Dữ liệu mẫu | 50% | Cần thêm đủ 200 xe, 800 lượt gửi |

**Phần chưa làm:**
- App Android: màn hình quét QR, biểu đồ doanh thu
- Dữ liệu mẫu chưa đủ số lượng theo yêu cầu đề
- Video demo

---

## 11. Tài khoản thử nghiệm

| Vai trò | Tên đăng nhập | Mật khẩu |
|---|---|---|
| Quản trị | `admin` | `123456` |
| Nhân viên | `nv01` | `123456` |
| Khách hàng | `kh01` | `123456` |
| Khách hàng | `kh02` | `123456` |

---

## 12. Hướng dẫn chạy dự án

```bash
# 1. Clone repo
git clone https://github.com/yuberu/Nhom4nguoi.git
cd Nhom4nguoi/backend

# 2. Tạo file .env
cp .env.example .env
# Điền DATABASE_URL và JWT_SECRET vào .env

# 3. Cài packages
npm install

# 4. Tạo bảng và dữ liệu mẫu
npm run db:init

# 5. Chạy server
npm run dev
# Mở http://localhost:3000 → thấy { trang_thai: "ok" } là thành công
```
