const express = require('express');
const router = express.Router();
const pool = require('../config/database');

// Xác thực thiết bị cổng bằng API Key
function xacThucCong(req, res, next) {
  const apiKey = req.header('x-api-key');

  if (!process.env.GATE_API_KEY) {
    return res.status(503).json({
      loi: 'Chưa cấu hình API Key cho cổng'
    });
  }

  if (!apiKey || apiKey !== process.env.GATE_API_KEY) {
    return res.status(401).json({
      loi: 'Thiết bị cổng không hợp lệ'
    });
  }

  next();
}

// =========================================
// POST /api/cong/vao
// Quét QR tại cổng vào
// =========================================

router.post('/vao', xacThucCong, async (req, res, next) => {
  const { qrToken, baiXeId } = req.body;

  if (!qrToken || !baiXeId) {
    return res.status(400).json({
      loi: 'Thiếu mã QR hoặc ID bãi xe'
    });
  }

  const client = await pool.connect();

  try {
    await client.query('BEGIN');

    // 1. Tìm và khóa đơn đặt chỗ
    const result = await client.query(
      `
      SELECT
        dc.id,
        dc.xe_id,
        dc.cho_do_id,
        dc.bat_dau,
        dc.het_han,
        dc.trang_thai,
        cd.bai_xe_id
      FROM dat_cho dc
      JOIN cho_do cd ON cd.id = dc.cho_do_id
      WHERE dc.qr_token = $1
      FOR UPDATE OF dc
      `,
      [qrToken]
    );

    if (result.rows.length === 0) {
      await client.query('ROLLBACK');

      return res.status(404).json({
        loi: 'Mã QR không tồn tại'
      });
    }

    const datCho = result.rows[0];

    // 2. Kiểm tra đúng bãi xe
    if (String(datCho.bai_xe_id) !== String(baiXeId)) {
      await client.query('ROLLBACK');

      return res.status(403).json({
        loi: 'Mã QR không thuộc bãi xe này'
      });
    }

    // 3. Kiểm tra trạng thái đặt chỗ
    if (datCho.trang_thai !== 'da_dat') {
      await client.query('ROLLBACK');

      return res.status(400).json({
        loi: 'Đơn đặt chỗ không còn hiệu lực'
      });
    }

    // 4. Kiểm tra thời gian hiệu lực
    const now = new Date();

    if (now < new Date(datCho.bat_dau)) {
      await client.query('ROLLBACK');

      return res.status(400).json({
        loi: 'Chưa đến thời gian vào bãi'
      });
    }

    if (now > new Date(datCho.het_han)) {
      await client.query('ROLLBACK');

      return res.status(400).json({
        loi: 'Đơn đặt chỗ đã hết hạn'
      });
    }

    // 5. Kiểm tra QR đã được sử dụng chưa
    const daSuDung = await client.query(
      `
      SELECT id
      FROM luot_gui
      WHERE dat_cho_id = $1
      LIMIT 1
      `,
      [datCho.id]
    );

    if (daSuDung.rows.length > 0) {
      await client.query('ROLLBACK');

      return res.status(409).json({
        loi: 'Mã QR đã được sử dụng'
      });
    }

    // 6. Tạo lượt gửi xe
    const luotGui = await client.query(
      `
      INSERT INTO luot_gui (
        xe_id,
        cho_do_id,
        dat_cho_id,
        gio_vao,
        trang_thai
      )
      VALUES ($1, $2, $3, NOW(), 'dang_gui')
      RETURNING id, gio_vao
      `,
      [
        datCho.xe_id,
        datCho.cho_do_id,
        datCho.id
      ]
    );

    // 7. Cập nhật trạng thái chỗ đỗ
    await client.query(
      `
      UPDATE cho_do
      SET trang_thai = 'dang_dung'
      WHERE id = $1
      `,
      [datCho.cho_do_id]
    );

    await client.query('COMMIT');

    // 8. Trả kết quả cho thiết bị cổng
    return res.status(200).json({
      thanhCong: true,
      thongBao: 'Quét QR thành công. Cho phép vào bãi.',
      moCong: true,
      data: {
        luotGuiId: luotGui.rows[0].id,
        xeId: datCho.xe_id,
        choDoId: datCho.cho_do_id,
        gioVao: luotGui.rows[0].gio_vao
      }
    });

  } catch (err) {
    await client.query('ROLLBACK');
    next(err);
  } finally {
    client.release();
  }
});

module.exports = router;