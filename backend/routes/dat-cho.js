import express from 'express';
import { randomBytes } from 'node:crypto';
import pool from '../config/database.js';
import { xacThuc } from '../middleware/authMiddleware.js';

const router = express.Router();

router.use(xacThuc);

// =========================================
// HÀM HỖ TRỢ
// =========================================

function layNguoiDungId(req) {
  return (
    req.nguoiDung?.id ??
    req.nguoiDung?.nguoiDungId ??
    req.nguoiDung?.userId
  );
}

function layIdDatCho(req) {
  const id = Number(req.params.id);

  if (!Number.isSafeInteger(id) || id <= 0) {
    return null;
  }

  return id;
}

function ghiLoi(tieuDe, error) {
  console.error(tieuDe);
  console.error('Message:', error.message);
  console.error('Code:', error.code);
  console.error('Detail:', error.detail);
  console.error('Constraint:', error.constraint);
}

function taoMaThanhToan() {
  return 'BX' + randomBytes(6).toString('hex').toUpperCase();
}

function kiemTraDangNhap(req, res) {
  const nguoiDungId = layNguoiDungId(req);

  if (!nguoiDungId) {
    res.status(401).json({
      thanhCong: false,
      thongBao: 'Vui lòng đăng nhập.',
    });

    return null;
  }

  return nguoiDungId;
}

function kiemTraId(req, res) {
  const id = layIdDatCho(req);

  if (!id) {
    res.status(400).json({
      thanhCong: false,
      thongBao: 'ID đơn đặt chỗ không hợp lệ.',
    });

    return null;
  }

  return id;
}

function traLoiLoi(res, error, tieuDe, thongBao) {
  ghiLoi(tieuDe, error);

  return res.status(500).json({
    thanhCong: false,
    thongBao,
  });
}

// =========================================
// LẤY CHI TIẾT ĐƠN THUỘC NGƯỜI DÙNG
// =========================================

async function layDatCho(id, nguoiDungId) {
  const result = await pool.query(
    `
    SELECT
      dc.*,
      bx.ten_bai,
      bx.dia_chi,
      bx.hinh_anh,
      bx.gia_gio,
      x.bien_so,
      x.ten_xe,
      x.loai_xe
    FROM dat_cho dc
    JOIN bai_xe bx ON dc.bai_xe_id = bx.id
    JOIN xe x ON dc.xe_id = x.id
    WHERE dc.id = $1
      AND dc.nguoi_dung_id = $2
    `,
    [id, nguoiDungId],
  );

  return result.rows[0] ?? null;
}

// =========================================
// GET: DANH SÁCH ĐẶT CHỖ
// =========================================

router.get('/', async (req, res) => {
  try {
    const nguoiDungId = kiemTraDangNhap(req, res);
    if (!nguoiDungId) return;

    const result = await pool.query(
      `
      SELECT
        dc.*,
        bx.ten_bai,
        bx.dia_chi,
        bx.hinh_anh,
        bx.gia_gio,
        x.bien_so,
        x.ten_xe,
        x.loai_xe
      FROM dat_cho dc
      JOIN bai_xe bx ON dc.bai_xe_id = bx.id
      JOIN xe x ON dc.xe_id = x.id
      WHERE dc.nguoi_dung_id = $1
      ORDER BY dc.ngay_tao DESC, dc.id DESC
      `,
      [nguoiDungId],
    );

    return res.status(200).json({
      thanhCong: true,
      thongBao: 'Lấy danh sách đặt chỗ thành công.',
      data: result.rows,
    });
  } catch (error) {
    return traLoiLoi(
      res,
      error,
      'Lỗi lấy danh sách đặt chỗ:',
      'Không thể lấy danh sách đặt chỗ.',
    );
  }
});

// =========================================
// GET: CHI TIẾT ĐẶT CHỖ
// =========================================

router.get('/:id', async (req, res) => {
  try {
    const nguoiDungId = kiemTraDangNhap(req, res);
    if (!nguoiDungId) return;

    const id = kiemTraId(req, res);
    if (!id) return;

    const datCho = await layDatCho(id, nguoiDungId);

    if (!datCho) {
      return res.status(404).json({
        thanhCong: false,
        thongBao: 'Không tìm thấy đơn đặt chỗ.',
      });
    }

    return res.status(200).json({
      thanhCong: true,
      thongBao: 'Lấy chi tiết đặt chỗ thành công.',
      data: datCho,
    });
  } catch (error) {
    return traLoiLoi(
      res,
      error,
      'Lỗi lấy chi tiết đặt chỗ:',
      'Không thể lấy chi tiết đặt chỗ.',
    );
  }
});

// =========================================
// POST: TẠO ĐƠN ĐẶT CHỖ
// =========================================

router.post('/', async (req, res) => {
  try {
    const nguoiDungId = kiemTraDangNhap(req, res);
    if (!nguoiDungId) return;

    const { baiXeId, xeId, soGio } = req.body ?? {};

    const idBaiXe = Number(baiXeId);
    const idXe = Number(xeId);
    const gioDat = Number(soGio);

    if (
      !Number.isSafeInteger(idBaiXe) ||
      idBaiXe <= 0 ||
      !Number.isSafeInteger(idXe) ||
      idXe <= 0 ||
      !Number.isInteger(gioDat) ||
      gioDat < 1 ||
      gioDat > 24
    ) {
      return res.status(400).json({
        thanhCong: false,
        thongBao:
          'Vui lòng chọn bãi xe, phương tiện và số giờ từ 1 đến 24.',
      });
    }

    // Kiểm tra bãi xe
    const baiXeResult = await pool.query(
      `
      SELECT
        id,
        ten_bai,
        dia_chi,
        hinh_anh,
        gia_gio,
        trang_thai
      FROM bai_xe
      WHERE id = $1
      `,
      [idBaiXe],
    );

    if (baiXeResult.rows.length === 0) {
      return res.status(404).json({
        thanhCong: false,
        thongBao: 'Bãi xe không tồn tại.',
      });
    }

    const baiXe = baiXeResult.rows[0];

    if (baiXe.trang_thai !== 'HOAT_DONG') {
      return res.status(400).json({
        thanhCong: false,
        thongBao: 'Bãi xe hiện không hoạt động.',
      });
    }

    if (
      baiXe.gia_gio === null ||
      !Number.isFinite(Number(baiXe.gia_gio)) ||
      Number(baiXe.gia_gio) <= 0
    ) {
      return res.status(400).json({
        thanhCong: false,
        thongBao: 'Giá bãi xe không hợp lệ.',
      });
    }

    // Kiểm tra xe thuộc tài khoản đang đăng nhập
    const xeResult = await pool.query(
      `
      SELECT id, bien_so, ten_xe, loai_xe
      FROM xe
      WHERE id = $1
        AND nguoi_dung_id = $2
      `,
      [idXe, nguoiDungId],
    );

    if (xeResult.rows.length === 0) {
      return res.status(404).json({
        thanhCong: false,
        thongBao:
          'Xe không tồn tại hoặc không thuộc tài khoản của bạn.',
      });
    }

    const xe = xeResult.rows[0];

    // Tạo đơn đặt chỗ
    const datChoResult = await pool.query(
      `
      INSERT INTO dat_cho (
        nguoi_dung_id,
        bai_xe_id,
        xe_id,
        so_gio,
        thoi_gian_bat_dau,
        thoi_gian_ket_thuc,
        tong_tien,
        trang_thai
      )
      VALUES (
        $1,
        $2,
        $3,
        $4::integer,
        NOW(),
        NOW() + ($4::integer * INTERVAL '1 hour'),
        $5::numeric * $4::numeric,
        'CHO_THANH_TOAN'
      )
      RETURNING *
      `,
      [
        nguoiDungId,
        idBaiXe,
        idXe,
        gioDat,
        baiXe.gia_gio,
      ],
    );

    return res.status(201).json({
      thanhCong: true,
      thongBao: 'Tạo đơn đặt chỗ thành công.',
      data: {
        ...datChoResult.rows[0],
        ten_bai: baiXe.ten_bai,
        dia_chi: baiXe.dia_chi,
        hinh_anh: baiXe.hinh_anh,
        gia_gio: baiXe.gia_gio,
        bien_so: xe.bien_so,
        ten_xe: xe.ten_xe,
        loai_xe: xe.loai_xe,
      },
    });
  } catch (error) {
    return traLoiLoi(
      res,
      error,
      'Lỗi tạo đơn đặt chỗ:',
      'Không thể tạo đơn đặt chỗ. Vui lòng thử lại.',
    );
  }
});

// =========================================
// POST: TẠO QR THANH TOÁN MBBANK
// =========================================

router.post('/:id/tao-qr', async (req, res) => {
  try {
    const nguoiDungId = kiemTraDangNhap(req, res);
    if (!nguoiDungId) return;

    const id = kiemTraId(req, res);
    if (!id) return;

    const datCho = await layDatCho(id, nguoiDungId);

    if (!datCho) {
      return res.status(404).json({
        thanhCong: false,
        thongBao: 'Không tìm thấy đơn đặt chỗ.',
      });
    }

    if (datCho.trang_thai !== 'CHO_THANH_TOAN') {
      return res.status(400).json({
        thanhCong: false,
        thongBao: 'Đơn này không còn chờ thanh toán.',
      });
    }

    // Lấy thông tin tài khoản từ .env
    const soTaiKhoan =
      process.env.SEPAY_ACCOUNT_NUMBER?.trim();

    const nganHang =
      process.env.SEPAY_BANK?.trim();

    if (!soTaiKhoan || !nganHang) {
      return res.status(500).json({
        thanhCong: false,
        thongBao: 'Chưa cấu hình tài khoản thanh toán.',
      });
    }

    const soTien = Number(datCho.tong_tien);

    if (
      !Number.isSafeInteger(soTien) ||
      soTien <= 0
    ) {
      return res.status(400).json({
        thanhCong: false,
        thongBao: 'Số tiền thanh toán không hợp lệ.',
      });
    }

    // Mỗi đơn có một mã riêng.
    // Gọi lại API vẫn giữ nguyên mã cũ.
    const maMoi = taoMaThanhToan();

    const maResult = await pool.query(
      `
      UPDATE dat_cho
      SET ma_thanh_toan =
        COALESCE(ma_thanh_toan, $1)
      WHERE id = $2
        AND nguoi_dung_id = $3
        AND trang_thai = 'CHO_THANH_TOAN'
      RETURNING ma_thanh_toan
      `,
      [maMoi, id, nguoiDungId],
    );

    if (maResult.rowCount === 0) {
      return res.status(409).json({
        thanhCong: false,
        thongBao: 'Đơn không còn chờ thanh toán.',
      });
    }

    const maThanhToan =
      maResult.rows[0].ma_thanh_toan;

    // Tạo URL ảnh QR SePay
    const qrUrl = new URL(
      'https://qr.sepay.vn/img',
    );

    qrUrl.searchParams.set('acc', soTaiKhoan);
    qrUrl.searchParams.set('bank', nganHang);
    qrUrl.searchParams.set('amount', String(soTien));
    qrUrl.searchParams.set('des', maThanhToan);

    // Tải ảnh QR để tương thích Flutter hiện tại
    const response = await fetch(qrUrl, {
      signal: AbortSignal.timeout(10000),
    });

    if (!response.ok) {
      throw new Error(
        `Không thể lấy QR. HTTP ${response.status}`,
      );
    }

    const contentType =
      response.headers.get('content-type');

    if (!contentType?.startsWith('image/')) {
      throw new Error('Phản hồi QR không phải ảnh.');
    }

    const buffer = Buffer.from(
      await response.arrayBuffer(),
    );

    const anhQR =
      `data:${contentType};base64,` +
      buffer.toString('base64');

    return res.status(200).json({
      thanhCong: true,
      thongBao: 'Tạo mã QR MBBank thành công.',
      data: {
        dat_cho_id: datCho.id,
        ma_dat_cho: datCho.ma_dat_cho,
        ma_thanh_toan: maThanhToan,
        tong_tien: soTien,
        trang_thai: datCho.trang_thai,
        phuong_thuc: 'SEPAY_MBBANK',
        anh_qr: anhQR,
      },
    });
  } catch (error) {
    return traLoiLoi(
      res,
      error,
      'Lỗi tạo mã QR SePay:',
      'Không thể tạo mã QR thanh toán.',
    );
  }
});

// =========================================
// GET: KIỂM TRA TRẠNG THÁI THANH TOÁN
// =========================================

router.get('/:id/trang-thai', async (req, res) => {
  try {
    const nguoiDungId = kiemTraDangNhap(req, res);
    if (!nguoiDungId) return;

    const id = kiemTraId(req, res);
    if (!id) return;

    const datCho = await layDatCho(id, nguoiDungId);

    if (!datCho) {
      return res.status(404).json({
        thanhCong: false,
        thongBao: 'Không tìm thấy đơn đặt chỗ.',
      });
    }

    return res.status(200).json({
      thanhCong: true,
      thongBao: 'Lấy trạng thái thanh toán thành công.',
      data: {
        dat_cho_id: datCho.id,
        ma_dat_cho: datCho.ma_dat_cho,
        ma_thanh_toan: datCho.ma_thanh_toan,
        tong_tien: Number(datCho.tong_tien),
        trang_thai: datCho.trang_thai,
        da_thanh_toan: [
          'DA_THANH_TOAN',
          'DANG_GUI',
          'HOAN_THANH',
        ].includes(datCho.trang_thai),
      },
    });
  } catch (error) {
    return traLoiLoi(
      res,
      error,
      'Lỗi kiểm tra thanh toán:',
      'Không thể kiểm tra trạng thái thanh toán.',
    );
  }
});

// =========================================
// KHÔNG CÒN API THANH TOÁN THỦ CÔNG
// =========================================

// Đã xóa:
// router.patch('/:id/thanh-toan', ...)

// Chỉ webhook SePay đã xác thực mới được
// cập nhật trạng thái DA_THANH_TOAN.

// =========================================
// PATCH: HỦY ĐƠN ĐẶT CHỖ
// =========================================

router.patch('/:id/huy', async (req, res) => {
  try {
    const nguoiDungId = kiemTraDangNhap(req, res);
    if (!nguoiDungId) return;

    const id = kiemTraId(req, res);
    if (!id) return;

    const result = await pool.query(
      `
      UPDATE dat_cho
      SET trang_thai = 'DA_HUY'
      WHERE id = $1
        AND nguoi_dung_id = $2
        AND trang_thai = 'CHO_THANH_TOAN'
      RETURNING *
      `,
      [id, nguoiDungId],
    );

    if (result.rows.length === 0) {
      return res.status(400).json({
        thanhCong: false,
        thongBao:
          'Không thể hủy đơn này hoặc đơn đã được thanh toán.',
      });
    }

    return res.status(200).json({
      thanhCong: true,
      thongBao: 'Hủy đơn đặt chỗ thành công.',
      data: result.rows[0],
    });
  } catch (error) {
    return traLoiLoi(
      res,
      error,
      'Lỗi hủy đặt chỗ:',
      'Không thể hủy đơn đặt chỗ.',
    );
  }
});

export default router;