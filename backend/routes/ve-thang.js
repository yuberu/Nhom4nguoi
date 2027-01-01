
const router = require('express').Router();
const pool = require('../config/database');
const query = (text, params) => pool.query(text, params);

async function giaoDich(callback) {
  const client = await pool.connect();

  try {
    await client.query('BEGIN');
    const ketQua = await callback(client);
    await client.query('COMMIT');
    return ketQua;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

const { xacThuc } = require('../middleware/authMiddleware');

const {
  HttpError,
  boc,
  layId,
  batBuocSoNguyen,
  batBuocTrongDanhSach,
} = require('../utils/http');

router.use(xacThuc);

const PHUONG_THUC = [
  'tien_mat',
  'chuyen_khoan',
  'vi_dien_tu',
];

// =========================================
// GET /api/ve-thang/gia
// Lấy đơn giá vé tháng
// =========================================

router.get('/gia', boc(async (req, res) => {
  const { id, vai_tro: vaiTro } = req.nguoiDung;

  const xeId = batBuocSoNguyen(req.query.xe_id, 'xe_id');
  const baiXeId = batBuocSoNguyen(
    req.query.bai_xe_id,
    'bai_xe_id',
  );

  const { rows: xeRows } = await query(
    `SELECT id, nguoi_dung_id, loai_xe
       FROM xe
      WHERE id = $1`,
    [xeId],
  );

  const xe = xeRows[0];

  if (!xe) {
    throw new HttpError(404, 'Không tìm thấy xe');
  }

  if (
    vaiTro === 'khach_hang' &&
    Number(xe.nguoi_dung_id) !== Number(id)
  ) {
    throw new HttpError(403, 'Đây không phải xe của bạn');
  }

  const { rows: giaRows } = await query(
    `SELECT gia_ve_thang
       FROM bang_gia
      WHERE bai_xe_id = $1
        AND loai_xe = $2
      LIMIT 1`,
    [baiXeId, xe.loai_xe],
  );

  const gia = giaRows[0];

  if (!gia || gia.gia_ve_thang == null) {
    throw new HttpError(
      404,
      'Bãi chưa thiết lập giá vé tháng cho loại xe này',
    );
  }

  const donGia = Number(gia.gia_ve_thang);

  if (!Number.isFinite(donGia) || donGia < 0) {
    throw new HttpError(400, 'Giá vé tháng không hợp lệ');
  }

  res.json({
    xe_id: xeId,
    bai_xe_id: baiXeId,
    loai_xe: xe.loai_xe,
    don_gia: donGia,
  });
}));

// =========================================
// GET /api/ve-thang
// Danh sách vé tháng
// =========================================

router.get('/', boc(async (req, res) => {
  const { id, vai_tro: vaiTro } = req.nguoiDung;

  const params = [];
  let loc = '';

  if (vaiTro === 'khach_hang') {
    params.push(id);
    loc = 'WHERE x.nguoi_dung_id = $1';
  }

  const { rows } = await query(
  `SELECT
    v.id,
    v.xe_id,
    v.bai_xe_id,
    v.ngay_bat_dau,
    v.ngay_het_han,
    v.gia,
    v.trang_thai,
    x.bien_so,
    b.ten AS ten_bai
 FROM ve_thang v
 JOIN xe x ON x.id = v.xe_id
 JOIN bai_xe b ON b.id = v.bai_xe_id
 ${loc}
 ORDER BY v.id DESC`,
    params,
  );

  res.json(rows);
}));

// =========================================
// POST /api/ve-thang
// Đăng ký vé tháng
// =========================================

router.post('/', boc(async (req, res) => {
  const { id, vai_tro: vaiTro } = req.nguoiDung;

  const xeId = batBuocSoNguyen(req.body.xe_id, 'xe_id');
  const baiXeId = batBuocSoNguyen(
    req.body.bai_xe_id,
    'bai_xe_id',
  );

  const soThang = req.body.so_thang === undefined
    ? 1
    : batBuocSoNguyen(req.body.so_thang, 'so_thang');

  if (soThang < 1 || soThang > 12) {
    throw new HttpError(400, 'Số tháng phải từ 1 đến 12');
  }

  const phuongThuc = batBuocTrongDanhSach(
    req.body.phuong_thuc || 'chuyen_khoan',
    PHUONG_THUC,
    'phuong_thuc',
  );

  const ve = await giaoDich(async (client) => {
    const { rows: xeRows } = await client.query(
      `SELECT id, nguoi_dung_id, loai_xe
         FROM xe
        WHERE id = $1
        FOR UPDATE`,
      [xeId],
    );

    const xe = xeRows[0];

    if (!xe) {
      throw new HttpError(404, 'Không tìm thấy xe');
    }

    if (
      vaiTro === 'khach_hang' &&
      Number(xe.nguoi_dung_id) !== Number(id)
    ) {
      throw new HttpError(403, 'Đây không phải xe của bạn');
    }

    const { rows: giaRows } = await client.query(
      `SELECT gia_ve_thang
         FROM bang_gia
        WHERE bai_xe_id = $1
          AND loai_xe = $2
        LIMIT 1`,
      [baiXeId, xe.loai_xe],
    );

    const gia = giaRows[0];

    if (!gia || gia.gia_ve_thang == null) {
      throw new HttpError(
        404,
        'Bãi chưa có bảng giá vé tháng cho loại xe này',
      );
    }

    const donGia = Number(gia.gia_ve_thang);

    if (!Number.isFinite(donGia) || donGia < 0) {
      throw new HttpError(400, 'Giá vé tháng không hợp lệ');
    }

    const dangCo = await client.query(
      `SELECT 1
         FROM ve_thang
        WHERE xe_id = $1
          AND bai_xe_id = $2
          AND trang_thai = 'hieu_luc'
          AND ngay_het_han >= CURRENT_DATE
        LIMIT 1`,
      [xeId, baiXeId],
    );

    if (dangCo.rowCount > 0) {
      throw new HttpError(
        409,
        'Xe này đang có vé tháng còn hiệu lực ở bãi này',
      );
    }

    const tongTien = donGia * soThang;

    const { rows } = await client.query(
      `INSERT INTO ve_thang (
         xe_id,
         bai_xe_id,
         ngay_bat_dau,
         ngay_het_han,
         gia
       )
       VALUES (
         $1,
         $2,
         CURRENT_DATE,
         CURRENT_DATE + ($3::int * INTERVAL '1 month')
           - INTERVAL '1 day',
         $4
       )
       RETURNING id,
                 xe_id,
                 bai_xe_id,
                 ngay_bat_dau,
                 ngay_het_han,
                 gia,
                 trang_thai`,
      [xeId, baiXeId, soThang, tongTien],
    );

    if (tongTien > 0) {
      await client.query(
        `INSERT INTO thanh_toan (
           ve_thang_id,
           so_tien,
           phuong_thuc
         )
         VALUES ($1, $2, $3)`,
        [rows[0].id, tongTien, phuongThuc],
      );
    }

    return {
      ...rows[0],
      so_thang: soThang,
      tong_tien: tongTien,
    };
  });

  res.status(201).json(ve);
}));

// =========================================
// PATCH /api/ve-thang/:id/gia-han
// Gia hạn vé tháng
// =========================================

router.patch('/:id/gia-han', boc(async (req, res) => {
  const veId = layId(req);
  const { id, vai_tro: vaiTro } = req.nguoiDung;

  const soThang = batBuocSoNguyen(
    req.body.so_thang,
    'so_thang',
  );

  if (soThang < 1 || soThang > 12) {
    throw new HttpError(400, 'Số tháng gia hạn phải từ 1 đến 12');
  }

  const ketQua = await giaoDich(async (client) => {
    const { rows: veRows } = await client.query(
      `SELECT
          v.id,
          v.xe_id,
          v.bai_xe_id,
          v.ngay_het_han,
          v.gia,
          v.trang_thai,
          x.nguoi_dung_id,
          x.loai_xe
         FROM ve_thang v
         JOIN xe x ON x.id = v.xe_id
        WHERE v.id = $1
        FOR UPDATE OF v`,
      [veId],
    );

    const ve = veRows[0];

    if (!ve) {
      throw new HttpError(404, 'Không tìm thấy vé tháng');
    }

    if (
      vaiTro === 'khach_hang' &&
      Number(ve.nguoi_dung_id) !== Number(id)
    ) {
      throw new HttpError(
        403,
        'Bạn không có quyền gia hạn vé tháng này',
      );
    }

    if (ve.trang_thai === 'da_huy') {
      throw new HttpError(
        409,
        'Vé đã hủy không thể gia hạn',
      );
    }

    const { rows: giaRows } = await client.query(
      `SELECT gia_ve_thang
         FROM bang_gia
        WHERE bai_xe_id = $1
          AND loai_xe = $2
        LIMIT 1`,
      [ve.bai_xe_id, ve.loai_xe],
    );

    const gia = giaRows[0];

    if (!gia || gia.gia_ve_thang == null) {
      throw new HttpError(
        404,
        'Bãi chưa thiết lập giá vé tháng cho loại xe này',
      );
    }

    const donGia = Number(gia.gia_ve_thang);
    const tongTien = donGia * soThang;

    if (
      !Number.isFinite(tongTien) ||
      tongTien < 0
    ) {
      throw new HttpError(400, 'Giá gia hạn không hợp lệ');
    }

    const { rows: updatedRows } = await client.query(
      `UPDATE ve_thang
          SET ngay_het_han =
                CASE
                  WHEN ngay_het_han >= CURRENT_DATE
                    THEN ngay_het_han
                         + ($2::int * INTERVAL '1 month')
                  ELSE CURRENT_DATE
                       + ($2::int * INTERVAL '1 month')
                       - INTERVAL '1 day'
                END,
              gia = COALESCE(gia, 0) + $3,
              trang_thai = 'hieu_luc'
        WHERE id = $1
        RETURNING id,
                  xe_id,
                  bai_xe_id,
                  ngay_bat_dau,
                  ngay_het_han,
                  gia,
                  trang_thai`,
      [veId, soThang, tongTien],
    );

    if (tongTien > 0) {
      await client.query(
        `INSERT INTO thanh_toan (
           ve_thang_id,
           so_tien,
           phuong_thuc
         )
         VALUES ($1, $2, $3)`,
        [veId, tongTien, 'chuyen_khoan'],
      );
    }

    return {
      ...updatedRows[0],
      so_thang: soThang,
      tong_tien: tongTien,
    };
  });

  res.json(ketQua);
}));

// =========================================
// PATCH /api/ve-thang/:id/huy
// Khách hàng được hủy vé của chính mình.
// Admin/nhân viên vẫn được hủy vé.
// =========================================

// PATCH /api/ve-thang/:id/huy - khách hàng hủy vé tháng
router.patch(
  '/:id/huy',
  boc(async (req, res) => {
    const ticketId = layId(req);
    const { id: userId, vai_tro: vaiTro } = req.nguoiDung;

    const ketQua = await giaoDich(async (client) => {
      const { rows } = await client.query(
        `SELECT
            v.id,
            v.xe_id,
            v.bai_xe_id,
            v.trang_thai,
            x.nguoi_dung_id
         FROM ve_thang v
         JOIN xe x ON x.id = v.xe_id
         WHERE v.id = $1
         FOR UPDATE OF v`,
        [ticketId],
      );

      const ve = rows[0];

      if (!ve) {
        throw new HttpError(
          404,
          'Không tìm thấy vé tháng',
        );
      }

      // Khách hàng chỉ được hủy vé của chính mình.
      if (
        vaiTro === 'khach_hang' &&
        Number(ve.nguoi_dung_id) !== Number(userId)
      ) {
        throw new HttpError(
          403,
          'Bạn không có quyền hủy vé tháng này',
        );
      }

      if (vaiTro !== 'khach_hang' &&
          vaiTro !== 'admin' &&
          vaiTro !== 'nhan_vien') {
        throw new HttpError(
          403,
          'Bạn không có quyền thực hiện thao tác này',
        );
      }

      if (ve.trang_thai !== 'hieu_luc') {
        throw new HttpError(
          400,
          'Vé tháng không còn hiệu lực để hủy',
        );
      }

      const { rows: updatedRows } = await client.query(
        `UPDATE ve_thang
            SET trang_thai = 'da_huy'
          WHERE id = $1
          RETURNING id, xe_id, bai_xe_id,
                    ngay_bat_dau, ngay_het_han,
                    gia, trang_thai`,
        [ticketId],
      );

      return updatedRows[0];
    });

    res.json(ketQua);
  }),
);

module.exports = router;
