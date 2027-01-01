import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import pool from '../config/database.js';

// ========================================
// TẠO TOKEN
// ========================================

const taoToken = (nguoiDung) => {
    return jwt.sign(
        {
            id: nguoiDung.id,
            vaiTro: nguoiDung.vai_tro,
        },
        process.env.JWT_SECRET,
        {
            expiresIn:
                process.env.JWT_EXPIRES_IN || '7d',
        }
    );
};

// ========================================
// ĐỊNH DẠNG NGƯỜI DÙNG
// ========================================

const dinhDangNguoiDung = (nguoiDung) => ({
    id: nguoiDung.id,
    ten_dang_nhap: nguoiDung.ten_dang_nhap,
    tenDangNhap: nguoiDung.ten_dang_nhap,
    ho_ten: nguoiDung.ho_ten,
    hoTen: nguoiDung.ho_ten,
    email: nguoiDung.email,
    so_dien_thoai: nguoiDung.so_dien_thoai,
    soDienThoai: nguoiDung.so_dien_thoai,
    vai_tro: nguoiDung.vai_tro,
    vaiTro: nguoiDung.vai_tro,
    anh_dai_dien: nguoiDung.anh_dai_dien,
    ngayTao: nguoiDung.tao_luc,
    tao_luc: nguoiDung.tao_luc,
});

// ========================================
// 1. ĐĂNG KÝ
// ========================================

export const dangKy = async (req, res) => {
    try {
        const tenDangNhap =
            req.body.ten_dang_nhap ??
            req.body.tenDangNhap;

        const hoTen =
            req.body.ho_ten ??
            req.body.hoTen;

        const email = req.body.email;

        const matKhau =
            req.body.mat_khau ??
            req.body.matKhau;

        const soDienThoai =
            req.body.so_dien_thoai ??
            req.body.soDienThoai;

        if (
            !tenDangNhap ||
            !hoTen ||
            !email ||
            !matKhau
        ) {
            return res.status(400).json({
                success: false,
                message:
                    'Vui lòng nhập đầy đủ thông tin',
            });
        }

        const tenDangNhapChuan =
            tenDangNhap.trim().toLowerCase();

        const emailChuan =
            email.trim().toLowerCase();

        if (
            !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(
                emailChuan
            )
        ) {
            return res.status(400).json({
                success: false,
                message: 'Email không hợp lệ',
            });
        }

        if (matKhau.length < 6) {
            return res.status(400).json({
                success: false,
                message:
                    'Mật khẩu phải có ít nhất 6 ký tự',
            });
        }

        // Lấy ID vai trò khách hàng từ database
        const ketQuaVaiTro = await pool.query(
            `SELECT id, ten
             FROM vai_tro
             WHERE LOWER(ten) = $1
             LIMIT 1`,
            ['khach_hang']
        );

        if (ketQuaVaiTro.rows.length === 0) {
            return res.status(500).json({
                success: false,
                message:
                    'Database chưa có vai trò khách hàng',
            });
        }

        const vaiTro = ketQuaVaiTro.rows[0];

        const matKhauMaHoa =
            await bcrypt.hash(matKhau, 10);

        const ketQua = await pool.query(
            `INSERT INTO nguoi_dung (
                ten_dang_nhap,
                mat_khau_hash,
                ho_ten,
                email,
                so_dien_thoai,
                vai_tro_id
            )
            VALUES ($1, $2, $3, $4, $5, $6)
            RETURNING
                id,
                ten_dang_nhap,
                ho_ten,
                email,
                so_dien_thoai,
                anh_dai_dien,
                tao_luc`,
            [
                tenDangNhapChuan,
                matKhauMaHoa,
                hoTen.trim(),
                emailChuan,
                soDienThoai?.trim() || null,
                vaiTro.id,
            ]
        );

        const nguoiDung = {
            ...ketQua.rows[0],
            vai_tro: vaiTro.ten,
        };

        return res.status(201).json({
            success: true,
            message: 'Đăng ký thành công',
            token: taoToken(nguoiDung),
            user: dinhDangNguoiDung(nguoiDung),
        });
    } catch (error) {
        if (error.code === '23505') {
            return res.status(409).json({
                success: false,
                message:
                    'Tên đăng nhập hoặc email đã được sử dụng',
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
        const tenDangNhap =
            req.body.ten_dang_nhap ??
            req.body.tenDangNhap;

        const email = req.body.email;

        const matKhau =
            req.body.mat_khau ??
            req.body.matKhau;

        const taiKhoan = tenDangNhap ?? email;

        if (!taiKhoan || !matKhau) {
            return res.status(400).json({
                success: false,
                message:
                    'Vui lòng nhập tài khoản và mật khẩu',
            });
        }

        const ketQua = await pool.query(
            `SELECT
                nd.id,
                nd.ten_dang_nhap,
                nd.mat_khau_hash,
                nd.ho_ten,
                nd.email,
                nd.so_dien_thoai,
                nd.anh_dai_dien,
                nd.tao_luc,
                vt.ten AS vai_tro
             FROM nguoi_dung nd
             JOIN vai_tro vt
                ON vt.id = nd.vai_tro_id
             WHERE LOWER(nd.ten_dang_nhap) = $1
                OR LOWER(nd.email) = $1
             LIMIT 1`,
            [taiKhoan.trim().toLowerCase()]
        );

        const nguoiDung = ketQua.rows[0];

        if (!nguoiDung) {
            return res.status(401).json({
                success: false,
                message:
                    'Tài khoản hoặc mật khẩu không đúng',
            });
        }

        const matKhauDung = await bcrypt.compare(
            matKhau,
            nguoiDung.mat_khau_hash
        );

        if (!matKhauDung) {
            return res.status(401).json({
                success: false,
                message:
                    'Tài khoản hoặc mật khẩu không đúng',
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
// 3. LẤY THÔNG TIN CÁ NHÂN
// ========================================

export const layThongTinCaNhan = async (
    req,
    res
) => {
    try {
        const ketQua = await pool.query(
            `SELECT
                nd.id,
                nd.ten_dang_nhap,
                nd.ho_ten,
                nd.email,
                nd.so_dien_thoai,
                nd.anh_dai_dien,
                nd.tao_luc,
                vt.ten AS vai_tro
             FROM nguoi_dung nd
             JOIN vai_tro vt
                ON vt.id = nd.vai_tro_id
             WHERE nd.id = $1`,
            [req.nguoiDung.id]
        );

        if (ketQua.rows.length === 0) {
            return res.status(404).json({
                success: false,
                message:
                    'Không tìm thấy người dùng',
            });
        }

        return res.status(200).json({
            success: true,
            user: dinhDangNguoiDung(
                ketQua.rows[0]
            ),
        });
    } catch (error) {
        console.error(
            'Lỗi lấy thông tin cá nhân:',
            error
        );

        return res.status(500).json({
            success: false,
            message:
                'Không thể lấy thông tin cá nhân',
        });
    }
};