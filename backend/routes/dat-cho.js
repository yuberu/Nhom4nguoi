const router = require('express').Router();
const pool = require('../config/database');
const { xacThuc } = require('../middleware/authMiddleware');

// Hàm truy vấn database
const query = (text, params) => pool.query(text, params);

// Xử lý lỗi bất đồng bộ
const boc = (fn) => (req, res, next) => {
  Promise.resolve(fn(req, res, next)).catch(next);
};

// Tạo lỗi HTTP
function loi(status, message) {
  const error = new Error(message);
  error.status = status;
  return error;
}

// Kiểm tra số nguyên dương
function batBuocSoNguyen(value, ten) {
  const number = Number(value);

  if (!Number.isInteger(number) || number <= 0) {
    throw loi(400, `${ten} phải là số nguyên dương`);
  }

  return number;
}

// Kiểm tra thời gian
function batBuocThoiGian(value, ten) {
  if (!value) {
    throw loi(400, `Vui lòng nhập ${ten}`);
  }

  const date = new Date(value);

  if (Number.isNaN(date.getTime())) {
    throw loi(400, `${ten} không hợp lệ`);
  }

  return date;
}

// Thực hiện giao dịch PostgreSQL
async function giaoDich(callback) {
  const client = await pool.connect();

  try {
    await client.query('BEGIN');

    const result = await callback(client);

    await client.query('COMMIT');

    return result;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

// Tất cả API đều yêu cầu đăng nhập
router.use(xacThuc);

const TRANG_THAI = [
  'da_dat',
  'da_huy',
  'het_han',
  'hoan_thanh',
];

// GET /api/dat-cho/nhac-thanh-toan
// Lấy đơn chưa thanh toán sau 30 phút
router.get('/nhac-thanh-toan', boc(async (req, res) => {
  const { id } = req.nguoiDung;

  const { rows } = await query(
    `SELECT
        dc.id,
        dc.bat_dau,
        dc.het_han,
        dc.tao_luc,
        dc.trang_thai,
        dc.trang_thai_thanh_toan,
        x.bien_so,
        cd.ma_cho,
        b.ten AS ten_bai
     FROM dat_cho dc
     JOIN xe x ON x.id = dc.xe_id
     JOIN cho_do cd ON cd.id = dc.cho_do_id
     JOIN bai_xe b ON b.id = cd.bai_xe_id
     WHERE dc.nguoi_dung_id = $1
       AND dc.trang_thai = 'da_dat'
       AND dc.trang_thai_thanh_toan = 'chua_thanh_toan'
       AND dc.tao_luc <= NOW() - INTERVAL '30 minutes'
     ORDER BY dc.tao_luc DESC`,
    [id]
  );

  res.json({
    thanhCong: true,
    soLuong: rows.length,
    thongBao: rows.length > 0
      ? 'Bạn có đơn đặt chỗ chưa thanh toán.'
      : 'Không có đơn đặt chỗ cần nhắc thanh toán.',
    duLieu: rows,
  });
}));

// GET /api/dat-cho
// Lấy danh sách đặt chỗ của người đang đăng nhập
router.get('/', boc(async (req, res) => {
  const { id } = req.nguoiDung;

  const params = [id];

  const dieuKien = [
    'dc.nguoi_dung_id = $1'
  ];

  // Lọc theo trạng thái nếu có
  if (req.query.trang_thai) {
    if (!TRANG_THAI.includes(req.query.trang_thai)) {
      throw loi(
        400,
        `trang_thai chỉ nhận: ${TRANG_THAI.join(', ')}`
      );
    }

    params.push(req.query.trang_thai);

    dieuKien.push(
      `dc.trang_thai = $${params.length}`
    );
  }

  const where = `WHERE ${dieuKien.join(' AND ')}`;

  const { rows } = await query(
    `SELECT
        dc.id,
        dc.bat_dau,
        dc.het_han,
        dc.trang_thai,
        dc.trang_thai_thanh_toan,
        dc.tao_luc,
        x.bien_so,
        cd.ma_cho,
        b.ten AS ten_bai,
        nd.ho_ten AS khach
     FROM dat_cho dc
     JOIN xe x ON x.id = dc.xe_id
     JOIN cho_do cd ON cd.id = dc.cho_do_id
     JOIN bai_xe b ON b.id = cd.bai_xe_id
     JOIN nguoi_dung nd ON nd.id = dc.nguoi_dung_id
     ${where}
     ORDER BY dc.id DESC`,
    params
  );

  res.json(rows);
}));

// POST /api/dat-cho
// Tạo đơn đặt chỗ
router.post('/', boc(async (req, res) => {
  const { id } = req.nguoiDung;

  const xeId = batBuocSoNguyen(
    req.body.xe_id,
    'xe_id'
  );

  const choId = batBuocSoNguyen(
    req.body.cho_do_id,
    'cho_do_id'
  );

  const batDau = batBuocThoiGian(
    req.body.bat_dau,
    'bat_dau'
  );

  const hetHan = batBuocThoiGian(
    req.body.het_han,
    'het_han'
  );

  if (hetHan <= batDau) {
    throw loi(400, 'het_han phải sau bat_dau');
  }

  const datCho = await giaoDich(async (client) => {
    const xe = (
      await client.query(
        `SELECT id, nguoi_dung_id, loai_xe
         FROM xe
         WHERE id = $1`,
        [xeId]
      )
    ).rows[0];

    if (!xe) {
      throw loi(404, 'Không tìm thấy xe');
    }

    // Chỉ được đặt chỗ bằng xe của chính mình
    if (String(xe.nguoi_dung_id) !== String(id)) {
      throw loi(403, 'Đây không phải xe của bạn');
    }

    const cho = (
      await client.query(
        `SELECT id, loai_xe, trang_thai
         FROM cho_do
         WHERE id = $1
         FOR UPDATE`,
        [choId]
      )
    ).rows[0];

    if (!cho) {
      throw loi(404, 'Không tìm thấy chỗ đỗ');
    }

    if (cho.loai_xe !== xe.loai_xe) {
      throw loi(400, 'Chỗ đỗ không phù hợp loại xe');
    }

    if (cho.trang_thai !== 'trong') {
      throw loi(409, 'Chỗ đỗ này không còn trống');
    }

    const { rows } = await client.query(
      `INSERT INTO dat_cho (
        nguoi_dung_id,
        xe_id,
        cho_do_id,
        bat_dau,
        het_han,
        trang_thai_thanh_toan
      )
      VALUES ($1, $2, $3, $4, $5, 'chua_thanh_toan')
      RETURNING
        id,
        xe_id,
        cho_do_id,
        bat_dau,
        het_han,
        tao_luc,
        trang_thai,
        trang_thai_thanh_toan`,
      [
        id,
        xeId,
        choId,
        batDau,
        hetHan,
      ]
    );

    await client.query(
      `UPDATE cho_do
       SET trang_thai = 'da_dat'
       WHERE id = $1`,
      [choId]
    );

    return rows[0];
  });

  res.status(201).json(datCho);
}));

// PATCH /api/dat-cho/:id/huy
// Hủy đặt chỗ và trả chỗ đỗ về trạng thái trống
router.patch('/:id/huy', boc(async (req, res) => {
  const datChoId = batBuocSoNguyen(
    req.params.id,
    'id'
  );

  const { id } = req.nguoiDung;

  const ketQua = await giaoDich(async (client) => {
    const dc = (
      await client.query(
        `SELECT *
         FROM dat_cho
         WHERE id = $1
         FOR UPDATE`,
        [datChoId]
      )
    ).rows[0];

    if (!dc) {
      throw loi(404, 'Không tìm thấy đặt chỗ');
    }

    // Chỉ được hủy đơn của chính mình
    if (String(dc.nguoi_dung_id) !== String(id)) {
      throw loi(
        403,
        'Đây không phải đặt chỗ của bạn'
      );
    }

    if (dc.trang_thai !== 'da_dat') {
      throw loi(
        409,
        'Đặt chỗ này không thể hủy nữa'
      );
    }

    const { rows } = await client.query(
      `UPDATE dat_cho
       SET trang_thai = 'da_huy'
       WHERE id = $1
       RETURNING
         id,
         trang_thai,
         trang_thai_thanh_toan`,
      [datChoId]
    );

    await client.query(
      `UPDATE cho_do
       SET trang_thai = 'trong'
       WHERE id = $1
         AND trang_thai = 'da_dat'`,
      [dc.cho_do_id]
    );

    return rows[0];
  });

  res.json(ketQua);
}));
// PATCH /api/dat-cho/:id/thanh-toan
// Xác nhận thanh toán mô phỏng
router.patch('/:id/thanh-toan', boc(async (req, res) => {
  const datChoId = batBuocSoNguyen(
    req.params.id,
    'id'
  );

  const { id } = req.nguoiDung;

  const { rows } = await query(
    `UPDATE dat_cho
     SET trang_thai_thanh_toan = 'da_thanh_toan'
     WHERE id = $1
       AND nguoi_dung_id = $2
       AND trang_thai = 'da_dat'
       AND trang_thai_thanh_toan = 'chua_thanh_toan'
     RETURNING
       id,
       xe_id,
       cho_do_id,
       bat_dau,
       het_han,
       trang_thai,
       trang_thai_thanh_toan`,
    [datChoId, id]
  );

  if (rows.length === 0) {
    throw loi(
      409,
      'Đơn không tồn tại, đã thanh toán hoặc không thể thanh toán'
    );
  }

  res.json({
    thanhCong: true,
    thongBao: 'Xác nhận thanh toán mô phỏng thành công',
    duLieu: rows[0],
  });
}));
module.exports = router;