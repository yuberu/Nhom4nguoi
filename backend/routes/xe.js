const router = require('express').Router();
const pool = require('../config/database');
const { xacThuc } = require('../middleware/authMiddleware');

const query = (text, params) => pool.query(text, params);

const {
  HttpError,
  boc,
  layId,
  batBuocChuoi,
  batBuocTrongDanhSach,
} = require('../utils/http');

// Các loại xe cho phép
const LOAI_XE = ['xe_may', 'o_to'];

router.use(xacThuc);

// GET /api/xe
// Khách hàng lấy danh sách xe của mình
router.get('/', boc(async (req, res) => {
  const { id } = req.nguoiDung;

  const { rows } = await query(
    `SELECT
        x.id,
        x.bien_so,
        x.loai_xe,
        x.hang_xe,
        x.nguoi_dung_id,
        nd.ho_ten AS chu_xe
     FROM xe x
     JOIN nguoi_dung nd ON nd.id = x.nguoi_dung_id
     WHERE x.nguoi_dung_id = $1
     ORDER BY x.id`,
    [id]
  );

  res.json(rows);
}));

// POST /api/xe
// Khách hàng đăng ký xe của mình
router.post('/', boc(async (req, res) => {
  const { id } = req.nguoiDung;

  const bienSo = batBuocChuoi(
    req.body.bien_so,
    'bien_so',
    4,
    20
  ).toUpperCase();

  const loaiXe = batBuocTrongDanhSach(
    req.body.loai_xe,
    LOAI_XE,
    'loai_xe'
  );

  const hangXe = req.body.hang_xe
    ? batBuocChuoi(req.body.hang_xe, 'hang_xe', 1, 50)
    : null;

  const { rows } = await query(
    `INSERT INTO xe (
        nguoi_dung_id,
        bien_so,
        loai_xe,
        hang_xe
     )
     VALUES ($1, $2, $3, $4)
     RETURNING
        id,
        bien_so,
        loai_xe,
        hang_xe,
        nguoi_dung_id`,
    [id, bienSo, loaiXe, hangXe]
  );

  res.status(201).json(rows[0]);
}));

// DELETE /api/xe/:id
// Khách hàng xóa xe của mình
router.delete('/:id', boc(async (req, res) => {
  const xeId = layId(req.params.id);
  const { id } = req.nguoiDung;

  const { rows } = await query(
    `SELECT id, nguoi_dung_id
     FROM xe
     WHERE id = $1`,
    [xeId]
  );

  if (!rows[0]) {
    throw new HttpError(404, 'Không tìm thấy xe');
  }

  if (String(rows[0].nguoi_dung_id) !== String(id)) {
    throw new HttpError(
      403,
      'Bạn không có quyền xóa xe này'
    );
  }

  await query(
    `DELETE FROM xe
     WHERE id = $1
       AND nguoi_dung_id = $2`,
    [xeId, id]
  );

  res.status(204).end();
}));

module.exports = router;