const router = require('express').Router();
const pool = require('../config/database');
const { xacThuc, phanQuyen } = require('../middleware/authMiddleware');

const {
  HttpError,
  boc,
  layId,
  batBuocChuoi,
  batBuocTrongDanhSach,
} = require('../utils/http');

const query = (text, params) => pool.query(text, params);

router.use(xacThuc);

const LOAI_XE = ['xe_may', 'o_to'];
const TRANG_THAI_BAI = ['hoat_dong', 'dong_cua'];
const TRANG_THAI_CHO = [
  'trong',
  'da_dat',
  'dang_dung',
  'bao_tri',
];

// Kiểm tra số không âm
function batBuocSoKhongAm(value, ten) {
  if (value === undefined || value === null || value === '') {
    throw new HttpError(400, `${ten} không được để trống`);
  }

  const number = Number(value);

  if (!Number.isFinite(number) || number < 0) {
    throw new HttpError(400, `${ten} không hợp lệ`);
  }

  return number;
}

// Kiểm tra tọa độ
function kiemTraToaDo(value, ten, min, max) {
  if (value === undefined || value === null || value === '') {
    return null;
  }

  const number = Number(value);

  if (!Number.isFinite(number) || number < min || number > max) {
    throw new HttpError(400, `${ten} không hợp lệ`);
  }

  return number;
}

// GET /api/bai-xe - Danh sách bãi xe
router.get('/', boc(async (req, res) => {
  const { rows } = await query(`
    SELECT
      b.id,
      b.ten,
      b.dia_chi,
      b.anh_url,
      b.trang_thai,
      b.latitude,
      b.longitude,
      COUNT(c.id)::int AS tong_cho,
      COUNT(c.id) FILTER (
        WHERE c.trang_thai = 'trong'
      )::int AS cho_trong
    FROM bai_xe b
    LEFT JOIN cho_do c ON c.bai_xe_id = b.id
    GROUP BY b.id
    ORDER BY b.id
  `);

  res.json(rows);
}));

// GET /api/bai-xe/:id - Chi tiết bãi xe
router.get('/:id', boc(async (req, res) => {
  const id = layId(req.params.id);

  const { rows } = await query(`
    SELECT
      b.id,
      b.ten,
      b.dia_chi,
      b.anh_url,
      b.trang_thai,
      b.latitude,
      b.longitude,
      COUNT(c.id)::int AS tong_cho,
      COUNT(c.id) FILTER (
        WHERE c.trang_thai = 'trong'
      )::int AS cho_trong
    FROM bai_xe b
    LEFT JOIN cho_do c ON c.bai_xe_id = b.id
    WHERE b.id = $1
    GROUP BY b.id
  `, [id]);

  if (!rows[0]) {
    throw new HttpError(404, 'Không tìm thấy bãi xe');
  }

  const gia = await query(`
    SELECT
      loai_xe,
      gia_theo_gio,
      gia_toi_da_ngay,
      gia_ve_thang
    FROM bang_gia
    WHERE bai_xe_id = $1
    ORDER BY loai_xe
  `, [id]);

  res.json({
    ...rows[0],
    bang_gia: gia.rows,
  });
}));

// GET /api/bai-xe/:id/cho-do
router.get('/:id/cho-do', boc(async (req, res) => {
  const id = layId(req.params.id);
  const params = [id];
  const dieuKien = ['bai_xe_id = $1'];

  if (req.query.trang_thai) {
    params.push(
      batBuocTrongDanhSach(
        req.query.trang_thai,
        TRANG_THAI_CHO,
        'trang_thai',
      ),
    );

    dieuKien.push(`trang_thai = $${params.length}`);
  }

  if (req.query.loai_xe) {
    params.push(
      batBuocTrongDanhSach(
        req.query.loai_xe,
        LOAI_XE,
        'loai_xe',
      ),
    );

    dieuKien.push(`loai_xe = $${params.length}`);
  }

  const { rows } = await query(`
    SELECT
      id,
      bai_xe_id,
      ma_cho,
      loai_xe,
      trang_thai
    FROM cho_do
    WHERE ${dieuKien.join(' AND ')}
    ORDER BY ma_cho
  `, params);

  res.json(rows);
}));

// POST /api/bai-xe - Thêm bãi xe
router.post(
  '/',
  phanQuyen('admin'),
  boc(async (req, res) => {
    const ten = batBuocChuoi(req.body.ten, 'ten', 2, 100);

    const diaChi = batBuocChuoi(
      req.body.dia_chi,
      'dia_chi',
      5,
      200,
    );

    const anhUrl = req.body.anh_url
      ? batBuocChuoi(req.body.anh_url, 'anh_url', 8, 500)
      : null;

    const latitude = kiemTraToaDo(
      req.body.latitude,
      'latitude',
      -90,
      90,
    );

    const longitude = kiemTraToaDo(
      req.body.longitude,
      'longitude',
      -180,
      180,
    );

    const { rows } = await query(`
      INSERT INTO bai_xe (
        ten,
        dia_chi,
        anh_url,
        latitude,
        longitude
      )
      VALUES ($1, $2, $3, $4, $5)
      RETURNING *
    `, [ten, diaChi, anhUrl, latitude, longitude]);

    res.status(201).json(rows[0]);
  }),
);

// PUT /api/bai-xe/:id - Sửa bãi xe
router.put(
  '/:id',
  phanQuyen('admin'),
  boc(async (req, res) => {
    const id = layId(req.params.id);

    const ten = batBuocChuoi(req.body.ten, 'ten', 2, 100);

    const diaChi = batBuocChuoi(
      req.body.dia_chi,
      'dia_chi',
      5,
      200,
    );

    const anhUrl = req.body.anh_url
      ? batBuocChuoi(req.body.anh_url, 'anh_url', 8, 500)
      : null;

    const trangThai = batBuocTrongDanhSach(
      req.body.trang_thai || 'hoat_dong',
      TRANG_THAI_BAI,
      'trang_thai',
    );

    const latitude = kiemTraToaDo(
      req.body.latitude,
      'latitude',
      -90,
      90,
    );

    const longitude = kiemTraToaDo(
      req.body.longitude,
      'longitude',
      -180,
      180,
    );

    const { rows } = await query(`
      UPDATE bai_xe
      SET
        ten = $2,
        dia_chi = $3,
        anh_url = $4,
        trang_thai = $5,
        latitude = $6,
        longitude = $7
      WHERE id = $1
      RETURNING *
    `, [
      id,
      ten,
      diaChi,
      anhUrl,
      trangThai,
      latitude,
      longitude,
    ]);

    if (!rows[0]) {
      throw new HttpError(404, 'Không tìm thấy bãi xe');
    }

    res.json(rows[0]);
  }),
);

// DELETE /api/bai-xe/:id - Xóa bãi xe
router.delete(
  '/:id',
  phanQuyen('admin'),
  boc(async (req, res) => {
    const id = layId(req.params.id);

    const { rowCount } = await query(
      'DELETE FROM bai_xe WHERE id = $1',
      [id],
    );

    if (!rowCount) {
      throw new HttpError(404, 'Không tìm thấy bãi xe');
    }

    res.status(204).end();
  }),
);

// POST /api/bai-xe/:id/cho-do - Thêm chỗ đỗ
router.post(
  '/:id/cho-do',
  phanQuyen('admin'),
  boc(async (req, res) => {
    const id = layId(req.params.id);

    const maCho = batBuocChuoi(
      req.body.ma_cho,
      'ma_cho',
      1,
      10,
    ).toUpperCase();

    const loaiXe = batBuocTrongDanhSach(
      req.body.loai_xe,
      LOAI_XE,
      'loai_xe',
    );

    const { rows } = await query(`
      INSERT INTO cho_do (
        bai_xe_id,
        ma_cho,
        loai_xe
      )
      VALUES ($1, $2, $3)
      RETURNING
        id,
        bai_xe_id,
        ma_cho,
        loai_xe,
        trang_thai
    `, [id, maCho, loaiXe]);

    res.status(201).json(rows[0]);
  }),
);

// PUT /api/bai-xe/:id/bang-gia - Cập nhật giá
router.put(
  '/:id/bang-gia',
  phanQuyen('admin'),
  boc(async (req, res) => {
    const id = layId(req.params.id);

    const loaiXe = batBuocTrongDanhSach(
      req.body.loai_xe,
      LOAI_XE,
      'loai_xe',
    );

    const giaGio = batBuocSoKhongAm(
      req.body.gia_theo_gio,
      'gia_theo_gio',
    );

    const giaNgay = batBuocSoKhongAm(
      req.body.gia_toi_da_ngay,
      'gia_toi_da_ngay',
    );

    const giaThang = batBuocSoKhongAm(
      req.body.gia_ve_thang,
      'gia_ve_thang',
    );

    const { rows } = await query(`
      INSERT INTO bang_gia (
        bai_xe_id,
        loai_xe,
        gia_theo_gio,
        gia_toi_da_ngay,
        gia_ve_thang
      )
      VALUES ($1, $2, $3, $4, $5)
      ON CONFLICT (bai_xe_id, loai_xe)
      DO UPDATE SET
        gia_theo_gio = EXCLUDED.gia_theo_gio,
        gia_toi_da_ngay = EXCLUDED.gia_toi_da_ngay,
        gia_ve_thang = EXCLUDED.gia_ve_thang
      RETURNING *
    `, [
      id,
      loaiXe,
      giaGio,
      giaNgay,
      giaThang,
    ]);

    res.json(rows[0]);
  }),
);

module.exports = router;