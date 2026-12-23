
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import {
  createHmac,
  randomBytes,
  randomInt,
  timingSafeEqual,
} from 'crypto';

import pool from '../config/db.js';
import { guiOtpDatLaiMatKhau } from '../services/emailService.js';

// ========================================
// HÀM HỖ TRỢ OTP
// ========================================

const OTP_TTL_MINUTES = 5;
const OTP_MAX_ATTEMPTS = 5;
const OTP_RESEND_SECONDS = 60;
const RESET_TOKEN_TTL_MINUTES = 10;

const hashBiMat = (value) => {
  return createHmac('sha256', process.env.JWT_SECRET)
    .update(value)
    .digest('hex');
};

const soSanhHash = (a, b) => {
  const bufferA = Buffer.from(a, 'hex');
  const bufferB = Buffer.from(b, 'hex');

  return (
    bufferA.length === bufferB.length &&
    timingSafeEqual(bufferA, bufferB)
  );
};

const chuanHoaEmail = (email) => email.trim().toLowerCase();

// ========================================
// 1. ĐĂNG KÝ TÀI KHOẢN
// ========================================

export const dangKy = async (req, res) => {
  try {
    const { email, matKhau, hoTen } = req.body;

    if (!email || !matKhau) {
      return res.status(400).json({
        thanhCong: false,
        loi: 'Vui lòng nhập email và mật khẩu',
      });
    }

    if (
      typeof email !== 'string' ||
      typeof matKhau !== 'string'
    ) {
      return res.status(400).json({
        thanhCong: false,
        loi: 'Dữ liệu đăng ký không hợp lệ',
      });
    }

    const emailChuanHoa = chuanHoaEmail(email);

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(emailChuanHoa)) {
      return res.status(400).json({
        thanhCong: false,
        loi: 'Email không hợp lệ',
      });
    }

    if (matKhau.length < 8) {
      return res.status(400).json({
        thanhCong: false,
        loi: 'Mật khẩu phải có ít nhất 8 ký tự',
      });
    }

    if (
      hoTen !== undefined &&
      hoTen !== null &&
      typeof hoTen !== 'string'
    ) {
      return res.status(400).json({
        thanhCong: false,
        loi: 'Họ tên không hợp lệ',
      });
    }

    if (!process.env.JWT_SECRET) {
      return res.status(500).json({
        thanhCong: false,
        loi: 'Máy chủ chưa cấu hình xác thực',
      });
    }

    const matKhauHash = await bcrypt.hash(matKhau, 10);

    const result = await pool.query(
      `INSERT INTO nguoi_dung
        (email, mat_khau_hash, ho_ten, vai_tro)
       VALUES ($1, $2, $3, 'KHACH')
       RETURNING id, email, ho_ten, vai_tro`,
      [
        emailChuanHoa,
        matKhauHash,
        hoTen?.trim() || null,
      ]
    );

    return res.status(201).json({
      thanhCong: true,
      thongBao: 'Đăng ký tài khoản thành công',
      nguoiDung: {
        id: result.rows[0].id,
        email: result.rows[0].email,
        hoTen: result.rows[0].ho_ten,
        vaiTro: result.rows[0].vai_tro,
      },
    });
  } catch (error) {
    console.error('Lỗi đăng ký:', error.message);

    if (error.code === '23505') {
      return res.status(409).json({
        thanhCong: false,
        loi: 'Email đã tồn tại',
      });
    }

    return res.status(500).json({
      thanhCong: false,
      loi: 'Lỗi máy chủ khi đăng ký tài khoản',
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
        thanhCong: false,
        loi: 'Vui lòng nhập email và mật khẩu',
      });
    }

    if (
      typeof email !== 'string' ||
      typeof matKhau !== 'string'
    ) {
      return res.status(400).json({
        thanhCong: false,
        loi: 'Dữ liệu đăng nhập không hợp lệ',
      });
    }

    const emailChuanHoa = chuanHoaEmail(email);

    if (!process.env.JWT_SECRET) {
      return res.status(500).json({
        thanhCong: false,
        loi: 'Máy chủ chưa cấu hình xác thực',
      });
    }

    const result = await pool.query(
      `SELECT id, email, mat_khau_hash, ho_ten, vai_tro
       FROM nguoi_dung
       WHERE email = $1`,
      [emailChuanHoa]
    );

    const nguoiDung = result.rows[0];

    if (
      !nguoiDung ||
      !(await bcrypt.compare(matKhau, nguoiDung.mat_khau_hash))
    ) {
      return res.status(401).json({
        thanhCong: false,
        loi: 'Email hoặc mật khẩu không đúng',
      });
    }

    const token = jwt.sign(
      {
        id: nguoiDung.id,
        vaiTro: nguoiDung.vai_tro,
      },
      process.env.JWT_SECRET,
      { expiresIn: '7d' }
    );

    return res.status(200).json({
      thanhCong: true,
      thongBao: 'Đăng nhập thành công',
      token,
      nguoiDung: {
        id: nguoiDung.id,
        email: nguoiDung.email,
        hoTen: nguoiDung.ho_ten,
        vaiTro: nguoiDung.vai_tro,
      },
    });
  } catch (error) {
    console.error('Lỗi đăng nhập:', error.message);

    return res.status(500).json({
      thanhCong: false,
      loi: 'Lỗi máy chủ khi đăng nhập',
    });
  }
};

// ========================================
// 3. LẤY THÔNG TIN NGƯỜI DÙNG HIỆN TẠI
// ========================================

export const layThongTinCaNhan = async (req, res) => {
  try {
    const userId = req.nguoiDung.id;

    const result = await pool.query(
      `SELECT id, email, ho_ten, vai_tro
       FROM nguoi_dung
       WHERE id = $1`,
      [userId]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        thanhCong: false,
        loi: 'Không tìm thấy tài khoản',
      });
    }

    const user = result.rows[0];

    return res.status(200).json({
      thanhCong: true,
      nguoiDung: {
        id: user.id,
        email: user.email,
        hoTen: user.ho_ten,
        vaiTro: user.vai_tro,
      },
    });
  } catch (error) {
    console.error('Lỗi lấy thông tin cá nhân:', error.message);

    return res.status(500).json({
      thanhCong: false,
      loi: 'Không thể lấy thông tin tài khoản',
    });
  }
};

// ========================================
// 4. YÊU CẦU OTP QUÊN MẬT KHẨU
// POST /api/auth/quen-mat-khau
// ========================================

export const quenMatKhau = async (req, res) => {
  try {
    const { email } = req.body;

    if (
      typeof email !== 'string' ||
      !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim())
    ) {
      return res.status(400).json({
        thanhCong: false,
        loi: 'Email không hợp lệ',
      });
    }

    if (!process.env.JWT_SECRET) {
      throw new Error('Chưa cấu hình JWT_SECRET');
    }

    const emailChuanHoa = chuanHoaEmail(email);

    const userResult = await pool.query(
      'SELECT id FROM nguoi_dung WHERE email = $1',
      [emailChuanHoa]
    );

    // Không tiết lộ email có đăng ký tài khoản hay không.
    if (userResult.rows.length === 0) {
      return res.status(200).json({
        thanhCong: true,
        thongBao: 'Nếu email tồn tại, mã OTP sẽ được gửi đến hộp thư của bạn.',
      });
    }

    const oldOtp = await pool.query(
      `SELECT last_sent_at
       FROM password_reset_otps
       WHERE email = $1`,
      [emailChuanHoa]
    );

    if (oldOtp.rows.length > 0) {
      const lastSentAt = new Date(oldOtp.rows[0].last_sent_at);
      const elapsedSeconds = (Date.now() - lastSentAt.getTime()) / 1000;

      if (elapsedSeconds < OTP_RESEND_SECONDS) {
        return res.status(429).json({
          thanhCong: false,
          loi: 'Vui lòng đợi 60 giây trước khi yêu cầu mã OTP mới',
        });
      }
    }

    const otp = randomInt(100000, 1000000).toString();
    const otpHash = hashBiMat(`${emailChuanHoa}:${otp}`);

    await pool.query(
      `INSERT INTO password_reset_otps
        (email, otp_hash, expires_at, attempts, last_sent_at,
         reset_token_hash, reset_token_expires_at)
       VALUES ($1, $2, NOW() + INTERVAL '5 minutes', 0, NOW(), NULL, NULL)
       ON CONFLICT (email)
       DO UPDATE SET
         otp_hash = EXCLUDED.otp_hash,
         expires_at = EXCLUDED.expires_at,
         attempts = 0,
         last_sent_at = NOW(),
         reset_token_hash = NULL,
         reset_token_expires_at = NULL`,
      [emailChuanHoa, otpHash]
    );

    try {
      await guiOtpDatLaiMatKhau(emailChuanHoa, otp);
    } catch (emailError) {
      await pool.query(
        'DELETE FROM password_reset_otps WHERE email = $1 AND otp_hash = $2',
        [emailChuanHoa, otpHash]
      );

      console.error('Lỗi gửi email OTP:', emailError.message);

      return res.status(500).json({
        thanhCong: false,
        loi: 'Không thể gửi email OTP. Vui lòng thử lại sau.',
      });
    }

    return res.status(200).json({
      thanhCong: true,
      thongBao: 'Nếu email tồn tại, mã OTP sẽ được gửi đến hộp thư của bạn.',
    });
  } catch (error) {
    console.error('Lỗi yêu cầu OTP:', error.message);

    return res.status(500).json({
      thanhCong: false,
      loi: 'Không thể xử lý yêu cầu lúc này',
    });
  }
};

// ========================================
// 5. XÁC THỰC OTP
// POST /api/auth/xac-thuc-otp
// ========================================

export const xacThucOtp = async (req, res) => {
  try {
    const { email, otp } = req.body;

    if (
      typeof email !== 'string' ||
      typeof otp !== 'string' ||
      !/^\d{6}$/.test(otp)
    ) {
      return res.status(400).json({
        thanhCong: false,
        loi: 'Email hoặc mã OTP không hợp lệ',
      });
    }

    if (!process.env.JWT_SECRET) {
      throw new Error('Chưa cấu hình JWT_SECRET');
    }

    const emailChuanHoa = chuanHoaEmail(email);

    const result = await pool.query(
      `SELECT otp_hash, expires_at, attempts
       FROM password_reset_otps
       WHERE email = $1`,
      [emailChuanHoa]
    );

    const record = result.rows[0];

    if (!record || new Date(record.expires_at).getTime() <= Date.now()) {
      return res.status(400).json({
        thanhCong: false,
        loi: 'Mã OTP không tồn tại hoặc đã hết hạn',
      });
    }

    if (record.attempts >= OTP_MAX_ATTEMPTS) {
      return res.status(429).json({
        thanhCong: false,
        loi: 'Bạn đã nhập sai OTP quá số lần cho phép. Hãy yêu cầu mã mới.',
      });
    }

    const otpHash = hashBiMat(`${emailChuanHoa}:${otp}`);

    if (!soSanhHash(otpHash, record.otp_hash)) {
      await pool.query(
        `UPDATE password_reset_otps
         SET attempts = attempts + 1
         WHERE email = $1`,
        [emailChuanHoa]
      );

      return res.status(400).json({
        thanhCong: false,
        loi: 'Mã OTP không chính xác',
      });
    }

    // Token ngẫu nhiên, chỉ gửi về ứng dụng sau khi OTP đúng.
    const resetToken = randomBytes(32).toString('hex');
    const resetTokenHash = hashBiMat(resetToken);

    await pool.query(
      `UPDATE password_reset_otps
       SET otp_hash = $2,
           expires_at = NOW(),
           reset_token_hash = $3,
           reset_token_expires_at = NOW() + INTERVAL '10 minutes'
       WHERE email = $1`,
      [
        emailChuanHoa,
        hashBiMat(`USED:${randomBytes(32).toString('hex')}`),
        resetTokenHash,
      ]
    );

    return res.status(200).json({
      thanhCong: true,
      thongBao: 'Xác thực OTP thành công',
      resetToken,
    });
  } catch (error) {
    console.error('Lỗi xác thực OTP:', error.message);

    return res.status(500).json({
      thanhCong: false,
      loi: 'Không thể xác thực OTP lúc này',
    });
  }
};

// ========================================
// 6. ĐẶT LẠI MẬT KHẨU
// POST /api/auth/dat-lai-mat-khau
// ========================================

export const datLaiMatKhau = async (req, res) => {
  const { email, resetToken, matKhauMoi } = req.body;

  if (
    typeof email !== 'string' ||
    typeof resetToken !== 'string' ||
    typeof matKhauMoi !== 'string'
  ) {
    return res.status(400).json({
      thanhCong: false,
      loi: 'Vui lòng nhập đầy đủ thông tin',
    });
  }

  if (matKhauMoi.length < 8) {
    return res.status(400).json({
      thanhCong: false,
      loi: 'Mật khẩu mới phải có ít nhất 8 ký tự',
    });
  }

  if (!process.env.JWT_SECRET) {
    return res.status(500).json({
      thanhCong: false,
      loi: 'Máy chủ chưa cấu hình xác thực',
    });
  }

  const emailChuanHoa = chuanHoaEmail(email);
  const resetTokenHash = hashBiMat(resetToken);
  const client = await pool.connect();

  try {
    await client.query('BEGIN');

    const result = await client.query(
      `SELECT reset_token_hash, reset_token_expires_at
       FROM password_reset_otps
       WHERE email = $1
       FOR UPDATE`,
      [emailChuanHoa]
    );

    const record = result.rows[0];

    if (
      !record ||
      !record.reset_token_hash ||
      !record.reset_token_expires_at ||
      new Date(record.reset_token_expires_at).getTime() <= Date.now() ||
      !soSanhHash(resetTokenHash, record.reset_token_hash)
    ) {
      await client.query('ROLLBACK');

      return res.status(400).json({
        thanhCong: false,
        loi: 'Phiên đặt lại mật khẩu không hợp lệ hoặc đã hết hạn',
      });
    }

    const matKhauHash = await bcrypt.hash(matKhauMoi, 10);

    await client.query(
      `UPDATE nguoi_dung
       SET mat_khau_hash = $1
       WHERE email = $2`,
      [matKhauHash, emailChuanHoa]
    );

    // Xóa token sau khi sử dụng để không thể dùng lại.
    await client.query(
      'DELETE FROM password_reset_otps WHERE email = $1',
      [emailChuanHoa]
    );

    await client.query('COMMIT');

    return res.status(200).json({
      thanhCong: true,
      thongBao: 'Đặt lại mật khẩu thành công. Vui lòng đăng nhập lại.',
    });
  } catch (error) {
    await client.query('ROLLBACK');

    console.error('Lỗi đặt lại mật khẩu:', error.message);

    return res.status(500).json({
      thanhCong: false,
      loi: 'Không thể đặt lại mật khẩu lúc này',
    });
  } finally {
    client.release();
  }
};
