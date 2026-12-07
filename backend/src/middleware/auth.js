
import jwt from 'jsonwebtoken';

// ========================================
// 1. XÁC THỰC JWT
// ========================================
export const xacThuc = (req, res, next) => {
  try {
    const authHeader = req.headers.authorization;

    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({
        thanhCong: false,
        loi: 'Vui lòng đăng nhập để tiếp tục',
      });
    }

    const token = authHeader.split(' ')[1];

    if (!process.env.JWT_SECRET) {
      return res.status(500).json({
        thanhCong: false,
        loi: 'Máy chủ chưa cấu hình JWT_SECRET',
      });
    }

    const decoded = jwt.verify(token, process.env.JWT_SECRET);

    req.nguoiDung = decoded;

    next();
  } catch (error) {
    return res.status(401).json({
      thanhCong: false,
      loi: 'Token không hợp lệ hoặc đã hết hạn',
    });
  }
};

// ========================================
// 2. KIỂM TRA QUYỀN QUẢN LÝ
// ========================================
export const chiQuanLy = (req, res, next) => {
  if (req.nguoiDung?.vaiTro !== 'QUAN_LY') {
    return res.status(403).json({
      thanhCong: false,
      loi: 'Bạn không có quyền truy cập chức năng quản lý',
    });
  }

  next();
};
