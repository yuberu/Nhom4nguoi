import express from 'express';
import crypto from 'crypto';
import pool from '../config/db.js';
import { xacThuc } from '../middleware/auth.js';

const router = express.Router();

router.use(xacThuc);

const PRICE_PER_HOUR = Number(
    process.env.PARKING_PRICE_PER_HOUR || 5000
);

const DEFAULT_CAPACITY = Number(
    process.env.PARKING_DEFAULT_CAPACITY || 50
);

const PAYMENT_EXPIRE_MINUTES = Number(
    process.env.PAYMENT_EXPIRE_MINUTES || 30
);

function taoMaThanhToan() {
    return (
        'PK' +
        Date.now().toString(36).toUpperCase() +
        crypto.randomBytes(3).toString('hex').toUpperCase()
    );
}

function layUserId(req) {
    return Number(req.nguoiDung?.id);
}

async function layChiTietDatCho(client, bookingId, userId) {
    const result = await client.query(
        `
        SELECT
            dc.*,
            bx.ten AS ten_bai_xe,
            bx.dia_chi,
            x.bien_so_xe,
            x.ten_xe
        FROM dat_cho dc
        JOIN bai_xe bx ON bx.id = dc.bai_xe_id
        LEFT JOIN xe x ON x.id = dc.xe_id
        WHERE dc.id = $1
          AND dc.nguoi_dung_id = $2
        `,
        [bookingId, userId]
    );

    return result.rows[0] ?? null;
}

// =========================================
// 1. DANH SÁCH ĐẶT CHỖ
// =========================================

router.get('/', async (req, res) => {
    try {
        const userId = layUserId(req);

        const result = await pool.query(
            `
            SELECT
                dc.*,
                bx.ten AS ten_bai_xe,
                bx.dia_chi,
                x.bien_so_xe,
                x.ten_xe
            FROM dat_cho dc
            JOIN bai_xe bx ON bx.id = dc.bai_xe_id
            LEFT JOIN xe x ON x.id = dc.xe_id
            WHERE dc.nguoi_dung_id = $1
            ORDER BY dc.id DESC
            `,
            [userId]
        );

        return res.json({
            thanh_cong: true,
            du_lieu: result.rows,
        });
    } catch (error) {
        console.error('Lỗi lấy danh sách đặt chỗ:', error);

        return res.status(500).json({
            thanh_cong: false,
            loi: 'Không thể lấy danh sách đặt chỗ',
        });
    }
});

// =========================================
// 2. TẠO ĐẶT CHỖ - TỰ ĐỘNG XÁC NHẬN
// =========================================

router.post('/', async (req, res) => {
    const client = await pool.connect();

    try {
        const userId = layUserId(req);

        const lotId = Number(
            req.body.baiXeId ?? req.body.bai_xe_id
        );

        const vehicleId = Number(
            req.body.xeId ?? req.body.xe_id
        );

        const hours = Number(
            req.body.soGio ?? req.body.so_gio
        );

        if (
            !Number.isInteger(userId) ||
            userId <= 0 ||
            !Number.isInteger(lotId) ||
            lotId <= 0 ||
            !Number.isInteger(vehicleId) ||
            vehicleId <= 0 ||
            !Number.isInteger(hours) ||
            hours < 1 ||
            hours > 72
        ) {
            return res.status(400).json({
                thanh_cong: false,
                loi: 'Thông tin đặt chỗ không hợp lệ',
            });
        }

        await client.query('BEGIN');

        // Khóa bãi xe để tránh hai khách cùng chiếm một chỗ
        // trong hai giao dịch đồng thời.
        const lotResult = await client.query(
            `
            SELECT id, ten, gia_moi_gio, suc_chua
            FROM bai_xe
            WHERE id = $1
            FOR UPDATE
            `,
            [lotId]
        );

        if (lotResult.rows.length === 0) {
            await client.query('ROLLBACK');

            return res.status(404).json({
                thanh_cong: false,
                loi: 'Không tìm thấy bãi xe',
            });
        }

        const lot = lotResult.rows[0];

        // Kiểm tra xe thuộc người đang đăng nhập.
        const vehicleResult = await client.query(
            `
            SELECT id
            FROM xe
            WHERE id = $1
              AND nguoi_dung_id = $2
            `,
            [vehicleId, userId]
        );

        if (vehicleResult.rows.length === 0) {
            await client.query('ROLLBACK');

            return res.status(403).json({
                thanh_cong: false,
                loi: 'Phương tiện không thuộc tài khoản của bạn',
            });
        }

        const start = new Date();
        const end = new Date(
            start.getTime() + hours * 60 * 60 * 1000
        );

        const capacity = Number(
            lot.suc_chua || DEFAULT_CAPACITY
        );

        // Đếm các đơn có khoảng thời gian bị trùng.
        // Đơn đã hết hạn thanh toán không còn chiếm chỗ.
        const occupiedResult = await client.query(
            `
            SELECT COUNT(*)::INTEGER AS so_cho_da_dat
            FROM dat_cho
            WHERE bai_xe_id = $1
              AND trang_thai <> 'da_huy'
              AND thoi_gian_bat_dau < $3
              AND thoi_gian_ket_thuc > $2
              AND (
                  COALESCE(
                      trang_thai_thanh_toan,
                      'da_thanh_toan'
                  ) = 'da_thanh_toan'
                  OR han_thanh_toan > NOW()
              )
            `,
            [lotId, start.toISOString(), end.toISOString()]
        );

        const occupied = Number(
            occupiedResult.rows[0].so_cho_da_dat
        );

        if (occupied >= capacity) {
            await client.query('ROLLBACK');

            return res.status(409).json({
                thanh_cong: false,
                loi: 'Bãi xe đã hết chỗ trong khoảng thời gian này',
            });
        }

        const price = Number(lot.gia_moi_gio || PRICE_PER_HOUR);
        const total = price * hours;

        const paymentCode = taoMaThanhToan();

        // Tự động xác nhận chỗ ngay khi còn sức chứa.
        // Thanh toán vẫn đang chờ.
        const insertResult = await client.query(
            `
            INSERT INTO dat_cho (
                nguoi_dung_id,
                bai_xe_id,
                xe_id,
                thoi_gian_bat_dau,
                thoi_gian_ket_thuc,
                trang_thai,
                gia_moi_gio,
                tong_tien,
                trang_thai_thanh_toan,
                ma_thanh_toan,
                han_thanh_toan
            )
            VALUES (
                $1, $2, $3, $4, $5,
                'da_xac_nhan',
                $6, $7,
                'chua_thanh_toan',
                $8,
                NOW() + ($9 * INTERVAL '1 minute')
            )
            RETURNING id
            `,
            [
                userId,
                lotId,
                vehicleId,
                start.toISOString(),
                end.toISOString(),
                price,
                total,
                paymentCode,
                PAYMENT_EXPIRE_MINUTES,
            ]
        );

        const bookingId = insertResult.rows[0].id;

        const booking = await layChiTietDatCho(
            client,
            bookingId,
            userId
        );

        await client.query('COMMIT');

        return res.status(201).json({
            thanh_cong: true,
            thong_bao: 'Đặt chỗ thành công. Bãi xe đã tự động xác nhận.',
            du_lieu: booking,
        });
    } catch (error) {
        await client.query('ROLLBACK');

        console.error('Lỗi tạo đặt chỗ:', error);

        return res.status(500).json({
            thanh_cong: false,
            loi: 'Không thể tạo đặt chỗ',
        });
    } finally {
        client.release();
    }
});

// =========================================
// 3. CHI TIẾT ĐẶT CHỖ
// =========================================

router.get('/:id', async (req, res) => {
    try {
        const userId = layUserId(req);
        const bookingId = Number(req.params.id);

        const booking = await layChiTietDatCho(
            pool,
            bookingId,
            userId
        );

        if (!booking) {
            return res.status(404).json({
                thanh_cong: false,
                loi: 'Không tìm thấy đặt chỗ',
            });
        }

        return res.json({
            thanh_cong: true,
            du_lieu: booking,
        });
    } catch (error) {
        console.error('Lỗi chi tiết đặt chỗ:', error);

        return res.status(500).json({
            thanh_cong: false,
            loi: 'Không thể lấy chi tiết đặt chỗ',
        });
    }
});

// =========================================
// 4. TẠO QR THANH TOÁN
// =========================================

router.post('/:id/thanh-toan', async (req, res) => {
    try {
        const userId = layUserId(req);
        const bookingId = Number(req.params.id);

        const result = await pool.query(
            `
            SELECT
                dc.*,
                bx.ten AS ten_bai_xe
            FROM dat_cho dc
            JOIN bai_xe bx ON bx.id = dc.bai_xe_id
            WHERE dc.id = $1
              AND dc.nguoi_dung_id = $2
            `,
            [bookingId, userId]
        );

        if (result.rows.length === 0) {
            return res.status(404).json({
                thanh_cong: false,
                loi: 'Không tìm thấy đặt chỗ',
            });
        }

        const booking = result.rows[0];

        if (booking.trang_thai === 'da_huy') {
            return res.status(400).json({
                thanh_cong: false,
                loi: 'Đặt chỗ đã bị hủy',
            });
        }

        if (
            booking.trang_thai_thanh_toan === 'da_thanh_toan'
        ) {
            return res.json({
                thanh_cong: true,
                da_thanh_toan: true,
                thong_bao: 'Đơn hàng đã được thanh toán',
                du_lieu: booking,
            });
        }

        if (
            !booking.han_thanh_toan ||
            new Date(booking.han_thanh_toan) <= new Date()
        ) {
            return res.status(400).json({
                thanh_cong: false,
                loi: 'Đơn đặt chỗ đã hết hạn thanh toán',
            });
        }

        const account = process.env.SEPAY_BANK_ACCOUNT;
        const bank = process.env.SEPAY_BANK_NAME;

        if (!account || !bank) {
            return res.status(500).json({
                thanh_cong: false,
                loi: 'Chưa cấu hình tài khoản nhận thanh toán',
            });
        }

        const params = new URLSearchParams({
            acc: account,
            bank,
            amount: String(booking.tong_tien),
            des: booking.ma_thanh_toan,
        });

        const qrUrl = `https://vietqr.app/img?${params.toString()}`;

        return res.json({
            thanh_cong: true,
            du_lieu: {
                dat_cho_id: booking.id,
                tong_tien: Number(booking.tong_tien),
                ma_thanh_toan: booking.ma_thanh_toan,
                qr_url: qrUrl,
                han_thanh_toan: booking.han_thanh_toan,
                trang_thai_thanh_toan:
                    booking.trang_thai_thanh_toan,
            },
        });
    } catch (error) {
        console.error('Lỗi tạo QR:', error);

        return res.status(500).json({
            thanh_cong: false,
            loi: 'Không thể tạo mã thanh toán',
        });
    }
});

// =========================================
// 5. KIỂM TRA TRẠNG THÁI THANH TOÁN
// =========================================

router.get('/:id/thanh-toan', async (req, res) => {
    try {
        const userId = layUserId(req);
        const bookingId = Number(req.params.id);

        const result = await pool.query(
            `
            SELECT
                id,
                trang_thai,
                trang_thai_thanh_toan,
                tong_tien,
                ma_thanh_toan,
                han_thanh_toan
            FROM dat_cho
            WHERE id = $1
              AND nguoi_dung_id = $2
            `,
            [bookingId, userId]
        );

        if (result.rows.length === 0) {
            return res.status(404).json({
                thanh_cong: false,
                loi: 'Không tìm thấy đặt chỗ',
            });
        }

        return res.json({
            thanh_cong: true,
            du_lieu: result.rows[0],
        });
    } catch (error) {
        console.error('Lỗi kiểm tra thanh toán:', error);

        return res.status(500).json({
            thanh_cong: false,
            loi: 'Không thể kiểm tra thanh toán',
        });
    }
});

// =========================================
// 6. HỦY ĐẶT CHỖ
// =========================================

router.put('/:id/huy', async (req, res) => {
    try {
        const userId = layUserId(req);
        const bookingId = Number(req.params.id);

        const result = await pool.query(
            `
            UPDATE dat_cho
            SET trang_thai = 'da_huy'
            WHERE id = $1
              AND nguoi_dung_id = $2
              AND trang_thai <> 'da_huy'
              AND COALESCE(
                  trang_thai_thanh_toan,
                  'chua_thanh_toan'
              ) <> 'da_thanh_toan'
            RETURNING *
            `,
            [bookingId, userId]
        );

        if (result.rows.length === 0) {
            return res.status(400).json({
                thanh_cong: false,
                loi: 'Không tìm thấy đơn, đơn đã hủy hoặc đã thanh toán',
            });
        }

        return res.json({
            thanh_cong: true,
            thong_bao: 'Hủy đặt chỗ thành công',
            du_lieu: result.rows[0],
        });
    } catch (error) {
        console.error('Lỗi hủy đặt chỗ:', error);

        return res.status(500).json({
            thanh_cong: false,
            loi: 'Không thể hủy đặt chỗ',
        });
    }
});

export default router;