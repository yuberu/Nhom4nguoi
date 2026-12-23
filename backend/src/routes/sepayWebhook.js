import express from 'express';
import pool from '../config/db.js';

const router = express.Router();

router.post('/', async (req, res) => {
    const client = await pool.connect();

    try {
        const expectedKey = process.env.SEPAY_WEBHOOK_API_KEY;
        const authorization = req.headers.authorization || '';

        if (
            !expectedKey ||
            authorization !== `Apikey ${expectedKey}`
        ) {
            return res.status(401).json({
                success: false,
                message: 'Unauthorized',
            });
        }

        const data = req.body;

        const transactionId = Number(data?.id);
        const amount = Number(data?.transferAmount);
        const transferType = data?.transferType;

        if (
            !Number.isSafeInteger(transactionId) ||
            transactionId <= 0 ||
            !Number.isSafeInteger(amount) ||
            amount <= 0
        ) {
            return res.status(400).json({
                success: false,
                message: 'Invalid transaction',
            });
        }

        // Chỉ nhận tiền vào.
        if (transferType !== 'in') {
            return res.json({ success: true });
        }

        const content = String(
            data.content || data.description || ''
        ).toUpperCase();

        const code = String(data.code || '').toUpperCase();

        await client.query('BEGIN');

        // Chống xử lý một giao dịch nhiều lần.
        const existing = await client.query(
            `
            SELECT id
            FROM thanh_toan
            WHERE sepay_transaction_id = $1
            `,
            [transactionId]
        );

        if (existing.rows.length > 0) {
            await client.query('COMMIT');
            return res.json({ success: true });
        }

        // Tìm đơn bằng mã chuyển khoản riêng.
        const bookingResult = await client.query(
            `
            SELECT *
            FROM dat_cho
            WHERE ma_thanh_toan IS NOT NULL
              AND (
                  UPPER(ma_thanh_toan) = $1
                  OR POSITION(
                      UPPER(ma_thanh_toan) IN $2
                  ) > 0
              )
            FOR UPDATE
            `,
            [code, content]
        );

        const booking = bookingResult.rows.find(
            (item) =>
                Number(item.tong_tien) === amount &&
                item.trang_thai !== 'da_huy' &&
                item.trang_thai_thanh_toan !== 'da_thanh_toan'
        );

        if (!booking) {
            // Lưu giao dịch chưa ghép được với đơn để đối soát.
            await client.query(
                `
                INSERT INTO thanh_toan (
                    dat_cho_id,
                    sepay_transaction_id,
                    so_tien,
                    ngan_hang,
                    ma_tham_chieu,
                    noi_dung,
                    payload
                )
                VALUES (NULL, $1, $2, $3, $4, $5, $6)
                ON CONFLICT (sepay_transaction_id) DO NOTHING
                `,
                [
                    transactionId,
                    amount,
                    data.gateway || null,
                    data.referenceCode || null,
                    content,
                    JSON.stringify(data),
                ]
            );

            await client.query('COMMIT');

            return res.json({
                success: true,
                message: 'Transaction received for reconciliation',
            });
        }

        await client.query(
            `
            INSERT INTO thanh_toan (
                dat_cho_id,
                sepay_transaction_id,
                so_tien,
                ngan_hang,
                ma_tham_chieu,
                noi_dung,
                payload
            )
            VALUES ($1, $2, $3, $4, $5, $6, $7)
            ON CONFLICT (sepay_transaction_id) DO NOTHING
            `,
            [
                booking.id,
                transactionId,
                amount,
                data.gateway || null,
                data.referenceCode || null,
                content,
                JSON.stringify(data),
            ]
        );

        await client.query(
            `
            UPDATE dat_cho
            SET trang_thai_thanh_toan = 'da_thanh_toan'
            WHERE id = $1
              AND trang_thai_thanh_toan <> 'da_thanh_toan'
            `,
            [booking.id]
        );

        await client.query('COMMIT');

        return res.json({
            success: true,
            message: 'Payment confirmed',
        });
    } catch (error) {
        await client.query('ROLLBACK');

        console.error('SePay webhook error:', error);

        return res.status(500).json({
            success: false,
            message: 'Webhook processing failed',
        });
    } finally {
        client.release();
    }
});

export default router;