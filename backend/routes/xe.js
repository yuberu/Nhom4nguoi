import express from 'express';
import pool from '../config/database.js';
import { xacThuc } from '../middleware/authMiddleware.js';

const router = express.Router();

// =========================================
// XÁC THỰC ĐĂNG NHẬP
// =========================================

router.use(xacThuc);

// =========================================
// HÀM LẤY ID NGƯỜI DÙNG TỪ JWT
// =========================================

function layNguoiDungId(req) {
    return (
        req.nguoiDung?.id ??
        req.nguoiDung?.nguoiDungId ??
        req.nguoiDung?.userId ??
        null
    );
}

// =========================================
// CHUẨN HÓA LOẠI PHƯƠNG TIỆN
// =========================================

function chuanHoaLoaiXe(value) {
    const loaiXe = String(value ?? '')
        .trim()
        .toUpperCase();

    switch (loaiXe) {
        case 'XE_MAY':
        case 'XE MÁY':
        case 'XE MAY':
        case 'MOTORBIKE':
        case 'MOTORCYCLE':
            return 'XE_MAY';

        case 'O_TO':
        case 'Ô TÔ':
        case 'O TO':
        case 'OTO':
        case 'CAR':
            return 'O_TO';

        default:
            return '';
    }
}

// =========================================
// HÀM ĐỌC DỮ LIỆU PHƯƠNG TIỆN
// =========================================

function docThongTinXe(body = {}) {
    return {
        bienSo: String(
            body.bienSo ??
            body.bien_so ??
            body.plate ??
            '',
        ).trim().toUpperCase(),

        loaiXe: chuanHoaLoaiXe(
            body.loaiXe ??
            body.loai_xe ??
            body.type ??
            '',
        ),

        tenXe: String(
            body.tenXe ??
            body.ten_xe ??
            body.brand ??
            '',
        ).trim(),
    };
}

// =========================================
// KIỂM TRA ID PHƯƠNG TIỆN
// =========================================

function idHopLe(id) {
    return Number.isSafeInteger(id) && id > 0;
}

// =========================================
// GET: LẤY DANH SÁCH PHƯƠNG TIỆN
// GET /api/xe
// =========================================

router.get('/', async (req, res) => {
    try {
        const nguoiDungId = layNguoiDungId(req);

        if (!nguoiDungId) {
            return res.status(401).json({
                thanhCong: false,
                thongBao: 'Không tìm thấy ID người dùng trong token.',
            });
        }

        const result = await pool.query(
            `
            SELECT
                id,
                nguoi_dung_id,
                bien_so,
                loai_xe,
                ten_xe,
                ngay_tao
            FROM xe
            WHERE nguoi_dung_id = $1
            ORDER BY ngay_tao DESC, id DESC
            `,
            [nguoiDungId],
        );

        return res.status(200).json({
            thanhCong: true,
            thongBao: 'Lấy danh sách xe thành công.',
            data: result.rows,
        });
    } catch (error) {
        console.error('Lỗi lấy danh sách xe:', error);

        return res.status(500).json({
            thanhCong: false,
            thongBao: 'Không thể lấy danh sách xe.',
        });
    }
});

// =========================================
// POST: THÊM PHƯƠNG TIỆN
// POST /api/xe
// =========================================

router.post('/', async (req, res) => {
    try {
        const nguoiDungId = layNguoiDungId(req);

        if (!nguoiDungId) {
            return res.status(401).json({
                thanhCong: false,
                thongBao: 'Không tìm thấy ID người dùng trong token.',
            });
        }

        const { bienSo, loaiXe, tenXe } =
            docThongTinXe(req.body);

        if (!bienSo) {
            return res.status(400).json({
                thanhCong: false,
                thongBao: 'Vui lòng nhập biển số xe.',
            });
        }

        if (!loaiXe) {
            return res.status(400).json({
                thanhCong: false,
                thongBao:
                    'Loại xe không hợp lệ. Chỉ chấp nhận xe máy hoặc ô tô.',
            });
        }

        const result = await pool.query(
            `
            INSERT INTO xe (
                nguoi_dung_id,
                bien_so,
                loai_xe,
                ten_xe
            )
            VALUES ($1, $2, $3, $4)
            RETURNING
                id,
                nguoi_dung_id,
                bien_so,
                loai_xe,
                ten_xe,
                ngay_tao
            `,
            [
                nguoiDungId,
                bienSo,
                loaiXe,
                tenXe || null,
            ],
        );

        return res.status(201).json({
            thanhCong: true,
            thongBao: 'Thêm phương tiện thành công.',
            data: result.rows[0],
        });
    } catch (error) {
        console.error('Lỗi thêm phương tiện:', error);

        if (error.code === '23505') {
            return res.status(409).json({
                thanhCong: false,
                thongBao: 'Biển số xe đã tồn tại.',
            });
        }

        if (error.code === '23503') {
            return res.status(400).json({
                thanhCong: false,
                thongBao: 'Tài khoản người dùng không tồn tại.',
            });
        }

        if (error.code === '23514') {
            return res.status(400).json({
                thanhCong: false,
                thongBao: 'Dữ liệu phương tiện không hợp lệ.',
            });
        }

        return res.status(500).json({
            thanhCong: false,
            thongBao: 'Không thể thêm phương tiện.',
        });
    }
});

// =========================================
// PUT: CẬP NHẬT PHƯƠNG TIỆN
// PUT /api/xe/:id
// =========================================

router.put('/:id', async (req, res) => {
    try {
        const nguoiDungId = layNguoiDungId(req);
        const id = Number(req.params.id);

        if (!nguoiDungId) {
            return res.status(401).json({
                thanhCong: false,
                thongBao: 'Không tìm thấy ID người dùng trong token.',
            });
        }

        if (!idHopLe(id)) {
            return res.status(400).json({
                thanhCong: false,
                thongBao: 'Mã phương tiện không hợp lệ.',
            });
        }

        const { bienSo, loaiXe, tenXe } =
            docThongTinXe(req.body);

        if (!bienSo) {
            return res.status(400).json({
                thanhCong: false,
                thongBao: 'Vui lòng nhập biển số xe.',
            });
        }

        if (!loaiXe) {
            return res.status(400).json({
                thanhCong: false,
                thongBao:
                    'Loại xe không hợp lệ. Chỉ chấp nhận xe máy hoặc ô tô.',
            });
        }

        const result = await pool.query(
            `
            UPDATE xe
            SET
                bien_so = $1,
                loai_xe = $2,
                ten_xe = $3
            WHERE id = $4
              AND nguoi_dung_id = $5
            RETURNING
                id,
                nguoi_dung_id,
                bien_so,
                loai_xe,
                ten_xe,
                ngay_tao
            `,
            [
                bienSo,
                loaiXe,
                tenXe || null,
                id,
                nguoiDungId,
            ],
        );

        if (result.rowCount === 0) {
            return res.status(404).json({
                thanhCong: false,
                thongBao: 'Không tìm thấy phương tiện.',
            });
        }

        return res.status(200).json({
            thanhCong: true,
            thongBao: 'Cập nhật phương tiện thành công.',
            data: result.rows[0],
        });
    } catch (error) {
        console.error('Lỗi cập nhật phương tiện:', error);

        if (error.code === '23505') {
            return res.status(409).json({
                thanhCong: false,
                thongBao: 'Biển số xe đã tồn tại.',
            });
        }

        if (error.code === '23514') {
            return res.status(400).json({
                thanhCong: false,
                thongBao: 'Dữ liệu phương tiện không hợp lệ.',
            });
        }

        return res.status(500).json({
            thanhCong: false,
            thongBao: 'Không thể cập nhật phương tiện.',
        });
    }
});

// =========================================
// DELETE: XÓA PHƯƠNG TIỆN
// DELETE /api/xe/:id
// =========================================

router.delete('/:id', async (req, res) => {
    try {
        const nguoiDungId = layNguoiDungId(req);
        const id = Number(req.params.id);

        if (!nguoiDungId) {
            return res.status(401).json({
                thanhCong: false,
                thongBao: 'Không tìm thấy ID người dùng trong token.',
            });
        }

        if (!idHopLe(id)) {
            return res.status(400).json({
                thanhCong: false,
                thongBao: 'Mã phương tiện không hợp lệ.',
            });
        }

        const result = await pool.query(
            `
            DELETE FROM xe
            WHERE id = $1
              AND nguoi_dung_id = $2
            RETURNING id
            `,
            [id, nguoiDungId],
        );

        if (result.rowCount === 0) {
            return res.status(404).json({
                thanhCong: false,
                thongBao: 'Không tìm thấy phương tiện.',
            });
        }

        return res.status(200).json({
            thanhCong: true,
            thongBao: 'Xóa phương tiện thành công.',
        });
    } catch (error) {
        console.error('Lỗi xóa phương tiện:', error);

        if (error.code === '23503') {
            return res.status(409).json({
                thanhCong: false,
                thongBao:
                    'Xe đang có dữ liệu đặt chỗ hoặc gửi xe nên không thể xóa.',
            });
        }

        return res.status(500).json({
            thanhCong: false,
            thongBao: 'Không thể xóa phương tiện.',
        });
    }
});

export default router;