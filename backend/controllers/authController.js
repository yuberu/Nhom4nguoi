import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import pool from '../config/database.js';

const taoToken = (nguoiDung) => {
    return jwt.sign(
        {
            id: nguoiDung.id,
            vaiTro: nguoiDung.vai_tro,
        },
        process.env.JWT_SECRET,
        {
            expiresIn: process.env.JWT_EXPIRES_IN || '7d',
        }
    );
};

const dinhDangNguoiDung = (nguoiDung) => ({
    id: nguoiDung.id,
    hoTen: nguoiDung.ho_ten,
    email: nguoiDung.email,
    soDienThoai: nguoiDung.so_dien_thoai,
    vaiTro: nguoiDung.vai_tro,
    ngayTao: nguoiDung.ngay_tao,
});

// ========================================
// 1. ĐĂNG KÝ
// ========================================
export const dangKy = async (req, res) => {
    try {
        const { hoTen, email, matKhau, soDienThoai } = req.body;

        if (!hoTen || !email || !matKhau) {
            return res.status(400).json({
                success: false,
                message: 'Vui lòng nhập đầy đủ thông tin',
            });
        }

        const emailChuan = email.trim().toLowerCase();

        if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(emailChuan)) {
            return res.status(400).json({
                success: false,
                message: 'Email không hợp lệ',
            });
        }

        if (matKhau.length < 6) {
            return res.status(400).json({
                success: false,
                message: 'Mật khẩu phải có ít nhất 6 ký tự',
            });
        }

        const matKhauMaHoa = await bcrypt.hash(matKhau, 10);

        const ketQua = await pool.query(
            `INSERT INTO nguoi_dung
                (ho_ten, email, mat_khau, so_dien_thoai, vai_tro)
             VALUES ($1, $2, $3, $4, 'KHACH')
             RETURNING id, ho_ten, email, so_dien_thoai,
                       vai_tro, ngay_tao`,
            [
                hoTen.trim(),
                emailChuan,
                matKhauMaHoa,
                soDienThoai?.trim() || null,
            ]
        );

        const nguoiDung = ketQua.rows[0];
        const token = taoToken(nguoiDung);

        return res.status(201).json({
            success: true,
            message: 'Đăng ký thành công',
            token,
            user: dinhDangNguoiDung(nguoiDung),
        });
    } catch (error) {
        if (error.code === '23505') {
            return res.status(409).json({
                success: false,
                message: 'Email đã được sử dụng',
            });
        }

        console.error('Lỗi đăng ký:', error);

        return res.status(500).json({
            success: false,
            message: 'Không thể đăng ký tài khoản',
        });
    }
};

// ========================================
// 2. ĐĂNG NHẬP
// ========================================
export const dangNhap = async (req, res) => {
    try {
        const { email, matKhau } = req.body;

        if (!email || !matKhau) {
            return res.status(400).json({
                success: false,
                message: 'Vui lòng nhập email và mật khẩu',
            });
        }

        const ketQua = await pool.query(
            `SELECT * FROM nguoi_dung
             WHERE email = $1`,
            [email.trim().toLowerCase()]
        );

        const nguoiDung = ketQua.rows[0];

        if (!nguoiDung) {
            return res.status(401).json({
                success: false,
                message: 'Email hoặc mật khẩu không đúng',
            });
        }

        const matKhauDung = await bcrypt.compare(
            matKhau,
            nguoiDung.mat_khau
        );

        if (!matKhauDung) {
            return res.status(401).json({
                success: false,
                message: 'Email hoặc mật khẩu không đúng',
            });
        }

        return res.status(200).json({
            success: true,
            message: 'Đăng nhập thành công',
            token: taoToken(nguoiDung),
            user: dinhDangNguoiDung(nguoiDung),
        });
    } catch (error) {
        console.error('Lỗi đăng nhập:', error);

        return res.status(500).json({
            success: false,
            message: 'Không thể đăng nhập',
        });
    }
};

// ========================================
// 3. THÔNG TIN CÁ NHÂN
// ========================================
export const layThongTinCaNhan = async (req, res) => {
    try {
        const ketQua = await pool.query(
            `SELECT id, ho_ten, email, so_dien_thoai,
                    vai_tro, ngay_tao
             FROM nguoi_dung
             WHERE id = $1`,
            [req.nguoiDung.id]
        );

        if (ketQua.rows.length === 0) {
            return res.status(404).json({
                success: false,
                message: 'Không tìm thấy người dùng',
            });
        }

        return res.json({
            success: true,
            user: dinhDangNguoiDung(ketQua.rows[0]),
        });
    } catch (error) {
        console.error('Lỗi lấy thông tin:', error);

        return res.status(500).json({
            success: false,
            message: 'Không thể lấy thông tin cá nhân',
        });
    }
};