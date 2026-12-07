
import express from 'express';
import pool from '../config/db.js';
import {
    xacThuc,
    chiQuanLy
} from '../middleware/auth.js';

const router = express.Router();

// ========================================
// 1. API LẤY TOÀN BỘ BÃI XE
// Dành cho khách hàng xem và đặt chỗ
// ========================================
router.get('/', async (req, res) => {
    try {
        const result = await pool.query(
            'SELECT * FROM bai_xe ORDER BY id ASC'
        );

        res.status(200).json({
            thanh_cong: true,
            du_lieu: result.rows
        });
    } catch (error) {
        console.error('Lỗi lấy danh sách bãi xe:', error.message);

        res.status(500).json({
            thanh_cong: false,
            loi: 'Không thể lấy danh sách bãi xe'
        });
    }
});

// ========================================
// 2. API LẤY BÃI XE CỦA QUẢN LÝ HIỆN TẠI
// Chỉ tài khoản QUAN_LY được truy cập
// ========================================
router.get(
    '/quan-ly',
    xacThuc,
    chiQuanLy,
    async (req, res) => {
        try {
            const userId = req.nguoiDung.id;

            const result = await pool.query(
                `SELECT *
                 FROM bai_xe
                 WHERE nguoi_quan_ly_id = $1
                 ORDER BY id ASC`,
                [userId]
            );

            return res.status(200).json({
                thanh_cong: true,
                thong_bao: 'Lấy danh sách bãi xe quản lý thành công',
                du_lieu: result.rows
            });

        } catch (error) {
            console.error(
                'Lỗi lấy bãi xe quản lý:',
                error.message
            );

            return res.status(500).json({
                thanh_cong: false,
                loi: 'Không thể lấy danh sách bãi xe quản lý'
            });
        }
    }
);

export default router;
