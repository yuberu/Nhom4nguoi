
const express = require('express');
const pool = require('../config/database');
const { xacThuc } = require('../middleware/authMiddleware');

const router = express.Router();

router.use(xacThuc);

// =========================================
// GET /api/thong-ke
// Thống kê dành riêng cho khách hàng
// =========================================

router.get('/', async (req, res) => {
  try {
    const nguoiDungId = req.nguoiDung.id;
    const vaiTro = req.nguoiDung.vai_tro;

    if (vaiTro !== 'khach_hang') {
      return res.status(403).json({
        thanhCong: false,
        thongBao: 'Chỉ khách hàng mới được xem thống kê này.',
      });
    }

    // 1. Tổng số lượt gửi xe
 const tongLuotGuiQuery = pool.query(
  `SELECT COUNT(*)::int AS tong_luot_gui
     FROM luot_gui lg
     JOIN xe x ON x.id = lg.xe_id
    WHERE x.nguoi_dung_id = $1`,
  [nguoiDungId],
);

    // 2. Tổng tiền đã thanh toán thực tế
    // Bao gồm thanh toán lượt gửi và vé tháng.
    const tongTienQuery = pool.query(
      `SELECT
        (
        COALESCE((
  SELECT SUM(tt.so_tien)
    FROM thanh_toan tt
    JOIN luot_gui lg
      ON lg.id = tt.luot_gui_id
    JOIN xe x
      ON x.id = lg.xe_id
   WHERE x.nguoi_dung_id = $1
), 0)
          +
          COALESCE((
            SELECT SUM(tt.so_tien)
              FROM thanh_toan tt
              JOIN ve_thang vt
                ON vt.id = tt.ve_thang_id
              JOIN xe x
                ON x.id = vt.xe_id
             WHERE x.nguoi_dung_id = $1
          ), 0)
        ) AS tong_tien_da_chi`,
      [nguoiDungId],
    );

    // 3. Lượt gửi xe trong 6 tháng gần nhất
    const bieuDoQuery = pool.query(
      `SELECT
      TO_CHAR(thang.thang, 'MM/YYYY') AS thang,
      COUNT(lg.id)::int AS so_luot_gui
   FROM GENERATE_SERIES(
      DATE_TRUNC('month', CURRENT_DATE) - INTERVAL '5 months',
      DATE_TRUNC('month', CURRENT_DATE),
      INTERVAL '1 month'
   ) AS thang(thang)
   LEFT JOIN (
      SELECT lg.id, lg.gio_vao
        FROM luot_gui lg
        JOIN xe x ON x.id = lg.xe_id
       WHERE x.nguoi_dung_id = $1
   ) lg
     ON lg.gio_vao >= thang.thang
    AND lg.gio_vao < thang.thang + INTERVAL '1 month'
   GROUP BY thang.thang
   ORDER BY thang.thang`,
  [nguoiDungId],
);

    // 4. Thống kê vé tháng
    const veThangQuery = pool.query(
      `SELECT
          COUNT(*) FILTER (
            WHERE trang_thai = 'hieu_luc'
              AND ngay_het_han >= CURRENT_DATE
          )::int AS ve_dang_hieu_luc,

          COUNT(*) FILTER (
            WHERE trang_thai = 'het_han'
               OR (
                 trang_thai = 'hieu_luc'
                 AND ngay_het_han < CURRENT_DATE
               )
          )::int AS ve_da_het_han

       FROM ve_thang vt
       JOIN xe x ON x.id = vt.xe_id
       WHERE x.nguoi_dung_id = $1`,
      [nguoiDungId],
    );

    const [
      tongLuotGuiResult,
      tongTienResult,
      bieuDoResult,
      veThangResult,
    ] = await Promise.all([
      tongLuotGuiQuery,
      tongTienQuery,
      bieuDoQuery,
      veThangQuery,
    ]);

    const tongLuotGui = tongLuotGuiResult.rows[0];
    const tongTien = tongTienResult.rows[0];
    const veThang = veThangResult.rows[0];

    return res.json({
      thanhCong: true,
      data: {
        tong_luot_gui: tongLuotGui.tong_luot_gui,
        tong_tien_da_chi: Number(tongTien.tong_tien_da_chi),

        bieu_do_luot_gui: bieuDoResult.rows,

        ve_thang: {
          dang_hieu_luc: veThang.ve_dang_hieu_luc,
          da_het_han: veThang.ve_da_het_han,
        },
      },
    });
  } catch (error) {
    console.error('Lỗi lấy thống kê khách hàng:', error);

    return res.status(500).json({
      thanhCong: false,
      thongBao: 'Không thể lấy thống kê khách hàng.',
    });
  }
});

module.exports = router;
