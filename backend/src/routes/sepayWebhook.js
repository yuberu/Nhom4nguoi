import express from 'express';
import crypto from 'crypto';
import pool from '../config/db.js';

// Router này KHÔNG dùng xacThuc: SePay gọi vào từ server của họ.
// Bảo vệ bằng API key trong header Authorization.
const router = express.Router();

function apiKeyHopLe(header) {
    const key = process.env.SEPAY_API_KEY;
    if (!key) return false;

    const expected = Buffer.from(`Apikey ${key}`);
    const actual = Buffer.from(header || '');

    return (
        expected.length === actual.length &&
        crypto.timingSafeEqual(expected, actual)
    );
}

function timMaThanhToan(body) {
    const nguon = `${body.code ?? ''} ${body.content ?? ''}`.toUpperCase();
    const match = nguon.match(/PK[A-Z0-9]{10,20}/);

    return match ? match[0] : null;
}

// SePay yêu cầu trả HTTP 200/201 kèm { success: true } thì mới coi là
// đã nhận. Các trường hợp bỏ qua cũng trả success để SePay không gọi lại mãi.
router.post('/sepay-webhook', async (req, res) => {
    if (!apiKeyHopLe(req.get('Authorization'))) {
        return res.status(401).json({ success: false });
    }

    const { transferType, transferAmount, id: sepayId } = req.body;

    // Chỉ xử lý tiền vào.
    if (transferType !== 'in') {
        return res.json({ success: true });
    }

    const maThanhToan = timMaThanhToan(req.body);

    if (!maThanhToan) {
        console.warn('SePay: không tìm thấy mã thanh toán', sepayId);
        return res.json({ success: true });
    }

    const client = await pool.connect();

    try {
        await client.query('BEGIN');

        const result = await client.query(
            `
            SELECT
                id,
                trang_thai,
                trang_thai_thanh_toan,
                tong_tien,
                han_thanh_toan > NOW() AS con_han
            FROM dat_cho
            WHERE ma_thanh_toan = $1
            FOR UPDATE
            `,
            [maThanhToan]
        );

        if (result.rows.length === 0) {
            await client.query('ROLLBACK');
            console.warn('SePay: không có đơn với mã', maThanhToan);
            return res.json({ success: true });
        }

        const booking = result.rows[0];

        // Đã thanh toán rồi (SePay gọi lại) -> bỏ qua, an toàn khi gọi trùng.
        if (booking.trang_thai_thanh_toan === 'da_thanh_toan') {
            await client.query('ROLLBACK');
            return res.json({ success: true });
        }

        if (Number(transferAmount) < Number(booking.tong_tien)) {
            await client.query('ROLLBACK');
            console.warn(
                `SePay: thiếu tiền đơn ${booking.id}: nhận ${transferAmount}, cần ${booking.tong_tien}`
            );
            return res.json({ success: true });
        }

        // Đơn đã hủy hoặc quá hạn: chỗ có thể đã nhường người khác,
        // không tự xác nhận. Cần hoàn tiền thủ công.
        if (booking.trang_thai === 'da_huy' || !booking.con_han) {
            await client.query('ROLLBACK');
            console.warn(
                `SePay: tiền về cho đơn ${booking.id} đã hủy/hết hạn (sepay id ${sepayId}). Cần hoàn tiền thủ công.`
            );
            return res.json({ success: true });
        }

        await client.query(
            `
            UPDATE dat_cho
            SET trang_thai_thanh_toan = 'da_thanh_toan'
            WHERE id = $1
            `,
            [booking.id]
        );

        await client.query('COMMIT');

        return res.json({ success: true });
    } catch (error) {
        try {
            await client.query('ROLLBACK');
        } catch (_) {}

        console.error('Lỗi webhook SePay:', error);

        // 500 để SePay thử gửi lại.
        return res.status(500).json({ success: false });
    } finally {
        client.release();
    }
});

export default router;
