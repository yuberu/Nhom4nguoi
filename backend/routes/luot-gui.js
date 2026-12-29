const express = require('express');
const QRCode = require('qrcode');
const pool = require('../config/database');
const { xacThuc } = require('../middleware/authMiddleware');

const router = express.Router();

router.use(xacThuc);

// Lấy danh sách lượt gửi của khách hàng
router.get('/', async (req, res) => {
    try {
        const nguoiDungId = req.nguoiDung.id;

        const result = await pool.query(
            `SELECT *
             FROM luot_gui
             WHERE nguoi_dung_id = $1
             ORDER BY thoi_gian_vao DESC`,
            [nguoiDungId]
        );

        return res.json({
            thanhCong: true,
            data: result.rows,
        });
    } catch (error) {
        console.error('Lỗi lấy lượt gửi:', error);

        return res.status(500).json({
            thanhCong: false,
            thongBao: 'Không thể lấy danh sách lượt gửi.',
        });
    }
});

// Tạo hoặc lấy QR của lượt gửi
router.get('/:id/qr', async (req, res) => {
    try {
        const nguoiDungId = req.nguoiDung.id;
        const luotGuiId = req.params.id;

        if (!/^[1-9]\d*$/.test(luotGuiId)) {
            return res.status(400).json({
                thanhCong: false,
                thongBao: 'Mã lượt gửi không hợp lệ.',
            });
        }

        const result = await pool.query(
            `UPDATE luot_gui
             SET ma_qr = COALESCE(
                 ma_qr,
                 gen_random_uuid()
             )
             WHERE id = $1
               AND nguoi_dung_id = $2
               AND trang_thai = 'DANG_GUI'
               AND thoi_gian_ra IS NULL
             RETURNING
                 id,
                 xe_id,
                 bai_xe_id,
                 thoi_gian_vao,
                 trang_thai,
                 ma_qr`,
            [luotGuiId, nguoiDungId]
        );

        if (result.rows.length === 0) {
            return res.status(404).json({
                thanhCong: false,
                thongBao: 'Không tìm thấy lượt gửi đang hoạt động.',
            });
        }

        const luotGui = result.rows[0];

        const qrImage = await QRCode.toDataURL(
            luotGui.ma_qr,
            {
                width: 400,
                margin: 2,
                errorCorrectionLevel: 'H',
            }
        );

        return res.json({
            thanhCong: true,
            data: {
                luot_gui_id: luotGui.id,
                xe_id: luotGui.xe_id,
                bai_xe_id: luotGui.bai_xe_id,
                thoi_gian_vao: luotGui.thoi_gian_vao,
                trang_thai: luotGui.trang_thai,
                anh_qr: qrImage,
            },
        });
    } catch (error) {
        console.error('Lỗi tạo QR gửi xe:', error);

        return res.status(500).json({
            thanhCong: false,
            thongBao: 'Không thể tạo mã QR gửi xe.',
        });
    }
});

module.exports = router;