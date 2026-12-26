import pool from '../config/database.js';

// ========================================
// 1. LẤY DANH SÁCH BÃI XE
// ========================================
export const layDanhSachBaiXe = async (req, res) => {
    try {
        const { search } = req.query;

        let sql = `
            SELECT
                id,
                ten_bai,
                dia_chi,
                mo_ta,
                hinh_anh,
                suc_chua,
                gia_gio,
                gia_thang,
                trang_thai,
                ngay_tao
            FROM bai_xe
            WHERE trang_thai = 'HOAT_DONG'
        `;

        const params = [];

        if (search && search.trim()) {
            sql += `
                AND (
                    ten_bai ILIKE $1
                    OR dia_chi ILIKE $1
                )
            `;

            params.push(`%${search.trim()}%`);
        }

        sql += ' ORDER BY id ASC';

        const ketQua = await pool.query(sql, params);

        return res.status(200).json({
            success: true,
            message: 'Lấy danh sách bãi xe thành công',
            total: ketQua.rowCount,
            data: ketQua.rows,
        });
    } catch (error) {
        console.error('Lỗi lấy danh sách bãi xe:', error);

        return res.status(500).json({
            success: false,
            message: 'Không thể lấy danh sách bãi xe',
        });
    }
};

// ========================================
// 2. LẤY CHI TIẾT BÃI XE
// ========================================
export const layChiTietBaiXe = async (req, res) => {
    try {
        const { id } = req.params;

        if (!/^\d+$/.test(id)) {
            return res.status(400).json({
                success: false,
                message: 'ID bãi xe không hợp lệ',
            });
        }

        const ketQua = await pool.query(
            `SELECT
                id,
                ten_bai,
                dia_chi,
                mo_ta,
                hinh_anh,
                suc_chua,
                gia_gio,
                gia_thang,
                trang_thai,
                ngay_tao
             FROM bai_xe
             WHERE id = $1
             AND trang_thai = 'HOAT_DONG'`,
            [id]
        );

        if (ketQua.rows.length === 0) {
            return res.status(404).json({
                success: false,
                message: 'Không tìm thấy bãi xe',
            });
        }

        return res.status(200).json({
            success: true,
            message: 'Lấy chi tiết bãi xe thành công',
            data: ketQua.rows[0],
        });
    } catch (error) {
        console.error('Lỗi lấy chi tiết bãi xe:', error);

        return res.status(500).json({
            success: false,
            message: 'Không thể lấy chi tiết bãi xe',
        });
    }
};