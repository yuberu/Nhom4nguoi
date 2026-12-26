import express from 'express';
import crypto from 'node:crypto';
import pool from '../config/database.js';

const router = express.Router();

// =========================================
// XÁC THỰC CHỮ KÝ WEBHOOK SEPAY
// =========================================

function xacThucChuKy(req) {
  const secret = process.env.SEPAY_WEBHOOK_SECRET;

  if (!secret) {
    throw new Error('Chưa cấu hình SEPAY_WEBHOOK_SECRET');
  }

  const timestamp = req.get('X-SePay-Timestamp');
  const signature = req.get('X-SePay-Signature');

  if (
    !timestamp ||
    !/^\d+$/.test(timestamp) ||
    !signature ||
    !/^sha256=[a-f0-9]{64}$/i.test(signature)
  ) {
    return false;
  }

  // Từ chối request cũ quá 5 phút
  const thoiGianHienTai = Math.floor(Date.now() / 1000);

  if (Math.abs(thoiGianHienTai - Number(timestamp)) > 300) {
    return false;
  }

  // SePay ký timestamp + dấu chấm + body gốc
  const expected = crypto
    .createHmac('sha256', secret)
    .update(`${timestamp}.`)
    .update(req.body)
    .digest('hex');

  const chuKyNhan = Buffer.from(signature.slice(7), 'hex');
  const chuKyTinh = Buffer.from(expected, 'hex');

  return crypto.timingSafeEqual(chuKyNhan, chuKyTinh);
}

// =========================================
// NHẬN WEBHOOK TỪ SEPAY
// =========================================

router.post('/', async (req, res) => {
  let client;

  try {
    // Không nhận request khi chưa cấu hình đầy đủ
    if (
      !process.env.SEPAY_WEBHOOK_SECRET ||
      !process.env.SEPAY_ACCOUNT_NUMBER
    ) {
      return res.status(503).json({
        success: false,
        message: 'Webhook chưa được cấu hình.',
      });
    }

    if (!Buffer.isBuffer(req.body)) {
      return res.status(500).json({
        success: false,
        message: 'Webhook chưa nhận được dữ liệu gốc.',
      });
    }

    if (!xacThucChuKy(req)) {
      return res.status(401).json({
        success: false,
        message: 'Chữ ký webhook không hợp lệ.',
      });
    }

    // Chỉ đọc dữ liệu sau khi xác thực chữ ký
    const data = JSON.parse(req.body.toString('utf8'));

    const sepayId = String(data.id ?? '');
    const maThanhToan = String(data.code ?? '')
      .trim()
      .toUpperCase();

    const soTien = Number(data.transferAmount);
    const noiDung = String(data.content ?? '');
    const maGiaoDich = String(data.referenceCode ?? '');
    const soTaiKhoan = String(data.accountNumber ?? '').trim();

    if (
      !/^\d+$/.test(sepayId) ||
      !Number.isSafeInteger(soTien) ||
      soTien <= 0 ||
      !['in', 'out'].includes(data.transferType)
    ) {
      return res.status(400).json({
        success: false,
        message: 'Dữ liệu giao dịch không hợp lệ.',
      });
    }

    // Chỉ nhận tiền vào tài khoản MBBank đã cấu hình
    if (
      data.transferType !== 'in' ||
      soTaiKhoan !== process.env.SEPAY_ACCOUNT_NUMBER.trim() ||
      data.gateway !== 'MBBank'
    ) {
      return res.status(200).json({
        success: true,
      });
    }

    client = await pool.connect();

    await client.query('BEGIN');

    // =========================================
    // KIỂM TRA GIAO DỊCH TRÙNG
    // =========================================

    const giaoDichMoi = await client.query(
      `
      INSERT INTO sepay_giao_dich (
        sepay_id,
        so_tien,
        noi_dung,
        ma_giao_dich,
        du_lieu,
        ket_qua
      )
      VALUES ($1, $2, $3, $4, $5::jsonb, 'DA_NHAN')
      ON CONFLICT (sepay_id) DO NOTHING
      RETURNING id
      `,
      [
        sepayId,
        soTien,
        noiDung,
        maGiaoDich,
        JSON.stringify(data),
      ]
    );

    // SePay gửi lại cùng một giao dịch
    if (giaoDichMoi.rowCount === 0) {
      await client.query('COMMIT');

      return res.status(200).json({
        success: true,
      });
    }

    // =========================================
    // TÌM ĐƠN ĐẶT CHỖ THEO MÃ THANH TOÁN
    // =========================================

    const ketQuaDon = await client.query(
      `
      SELECT
        id,
        tong_tien,
        trang_thai
      FROM dat_cho
      WHERE ma_thanh_toan = $1
      FOR UPDATE
      `,
      [maThanhToan]
    );

    let ketQua = 'KHONG_TIM_THAY_DON';
    let datChoId = null;

    if (ketQuaDon.rowCount > 0) {
      const datCho = ketQuaDon.rows[0];
      datChoId = datCho.id;

      if (datCho.trang_thai !== 'CHO_THANH_TOAN') {
        ketQua = 'DON_KHONG_CHO_THANH_TOAN';
      } else if (Number(datCho.tong_tien) !== soTien) {
        ketQua = 'SAI_SO_TIEN';
      } else {
        // =====================================
        // XÁC NHẬN THANH TOÁN THÀNH CÔNG
        // =====================================

        await client.query(
          `
          UPDATE dat_cho
          SET trang_thai = 'DA_THANH_TOAN'
          WHERE id = $1
          `,
          [datCho.id]
        );

        ketQua = 'THANH_CONG';
      }
    }

    // Lưu kết quả để đối soát nếu chuyển sai tiền
    await client.query(
      `
      UPDATE sepay_giao_dich
      SET
        dat_cho_id = $1,
        ket_qua = $2
      WHERE sepay_id = $3
      `,
      [datChoId, ketQua, sepayId]
    );

    await client.query('COMMIT');

    console.log(
      `[SePay] Giao dịch ${sepayId}: ${ketQua}`
    );

    return res.status(200).json({
      success: true,
    });
  } catch (error) {
    if (client) {
      await client.query('ROLLBACK').catch(() => {});
    }

    console.error('Lỗi webhook SePay:', error.message);

    return res.status(500).json({
      success: false,
      message: 'Không thể xử lý giao dịch.',
    });
  } finally {
    if (client) {
      client.release();
    }
  }
});

export default router;