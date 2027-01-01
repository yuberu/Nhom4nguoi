
const router = require('express').Router();
const pool = require('../config/database');

const { xacThuc } = require('../middleware/authMiddleware');

const {
  HttpError,
  boc,
  layId,
  batBuocSoNguyen,
  batBuocThoiGian,
} = require('../utils/http');

const query = (text, params) => pool.query(text, params);

const TRANG_THAI = [
  'da_dat',
  'da_huy',
  'het_han',
  'hoan_thanh',
];

// =========================================
// GIAO DỊCH DATABASE
// =========================================

async function giaoDich(callback) {
  const client = await pool.connect();

  try {
    await client.query('BEGIN');

    const ketQua = await callback(client);

    await client.query('COMMIT');

    return ketQua;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

// =========================================
// LẤY THÔNG TIN ĐƠN ĐẶT CHỖ KÈM GIÁ
// =========================================

async function layThongTinDatCho(client, datChoId) {
  const { rows } = await client.query(
    `SELECT
        dc.id,
        dc.nguoi_dung_id,
        dc.xe_id,
        dc.cho_do_id,
        dc.bat_dau,
        dc.het_han,
        dc.trang_thai,
        dc.trang_thai_thanh_toan,
        dc.qr_token,
        dc.tao_luc,
        x.bien_so,
        cd.ma_cho,
        b.ten AS ten_bai,
        nd.ho_ten AS khach,
        LEAST(
          bg.gia_theo_gio *
          CEIL(
            EXTRACT(
              EPOCH FROM (dc.het_han - dc.bat_dau)
            ) / 3600
          ),
          bg.gia_toi_da_ngay
        ) AS tong_tien
     FROM dat_cho dc
     JOIN xe x
       ON x.id = dc.xe_id
     JOIN cho_do cd
       ON cd.id = dc.cho_do_id
     JOIN bai_xe b
       ON b.id = cd.bai_xe_id
     JOIN nguoi_dung nd
       ON nd.id = dc.nguoi_dung_id
     LEFT JOIN bang_gia bg
       ON bg.bai_xe_id = cd.bai_xe_id
      AND bg.loai_xe = x.loai_xe
     WHERE dc.id = $1`,
    [datChoId],
  );

  return rows[0];
}

// =========================================
// KIỂM TRA BẢNG GIÁ
// =========================================

async function kiemTraBangGia(
  client,
  baiXeId,
  loaiXe,
) {
  const { rows } = await client.query(
    `SELECT gia_theo_gio, gia_toi_da_ngay
       FROM bang_gia
      WHERE bai_xe_id = $1
        AND loai_xe = $2
      LIMIT 1`,
    [baiXeId, loaiXe],
  );

  const gia = rows[0];

  if (!gia) {
    throw new HttpError(
      404,
      'Bãi chưa có bảng giá cho loại xe này',
    );
  }

  return gia;
}

router.use(xacThuc);

// =========================================
// GET /api/dat-cho/gia
// Lấy bảng giá của một phương tiện
// =========================================

router.get('/gia', boc(async (req, res) => {
  const xeId = batBuocSoNguyen(
    req.query.xe_id,
    'xe_id',
  );

  const baiXeId = batBuocSoNguyen(
    req.query.bai_xe_id,
    'bai_xe_id',
  );

  const { id, vai_tro: vaiTro } = req.nguoiDung;

  const { rows: xeRows } = await query(
    `SELECT id, nguoi_dung_id, loai_xe
       FROM xe
      WHERE id = $1`,
    [xeId],
  );

  const xe = xeRows[0];

  if (!xe) {
    throw new HttpError(404, 'Không tìm thấy xe');
  }

  if (
    vaiTro === 'khach_hang' &&
    Number(xe.nguoi_dung_id) !== Number(id)
  ) {
    throw new HttpError(
      403,
      'Đây không phải xe của bạn',
    );
  }

  const { rows: giaRows } = await query(
    `SELECT gia_theo_gio, gia_toi_da_ngay
       FROM bang_gia
      WHERE bai_xe_id = $1
        AND loai_xe = $2
      LIMIT 1`,
    [baiXeId, xe.loai_xe],
  );

  const gia = giaRows[0];

  if (!gia) {
    throw new HttpError(
      404,
      'Bãi chưa có bảng giá cho loại xe này',
    );
  }

  res.json({
    xe_id: xeId,
    bai_xe_id: baiXeId,
    loai_xe: xe.loai_xe,
    gia_theo_gio: Number(gia.gia_theo_gio),
    gia_toi_da_ngay: Number(gia.gia_toi_da_ngay),
  });
}));

// =========================================
// GET /api/dat-cho
// Lấy danh sách đơn đặt chỗ
// =========================================

router.get('/', boc(async (req, res) => {
  const { id, vai_tro: vaiTro } = req.nguoiDung;

  const params = [];
  const dieuKien = [];

  if (vaiTro === 'khach_hang') {
    params.push(id);

    dieuKien.push(
      `dc.nguoi_dung_id = $${params.length}`,
    );
  }

  if (req.query.trang_thai) {
    if (!TRANG_THAI.includes(req.query.trang_thai)) {
      throw new HttpError(
        400,
        `trang_thai chỉ nhận: ${TRANG_THAI.join(', ')}`,
      );
    }

    params.push(req.query.trang_thai);

    dieuKien.push(
      `dc.trang_thai = $${params.length}`,
    );
  }

  const where = dieuKien.length
    ? `WHERE ${dieuKien.join(' AND ')}`
    : '';

  const { rows } = await query(
    `SELECT
        dc.id,
        dc.xe_id,
        dc.cho_do_id,
        dc.bat_dau,
        dc.het_han,
        dc.trang_thai,
        dc.trang_thai_thanh_toan,
        dc.qr_token,
        dc.tao_luc,
        x.bien_so,
        cd.ma_cho,
        b.ten AS ten_bai,
        nd.ho_ten AS khach,
        LEAST(
          bg.gia_theo_gio *
          CEIL(
            EXTRACT(
              EPOCH FROM (dc.het_han - dc.bat_dau)
            ) / 3600
          ),
          bg.gia_toi_da_ngay
        ) AS tong_tien
     FROM dat_cho dc
     JOIN xe x
       ON x.id = dc.xe_id
     JOIN cho_do cd
       ON cd.id = dc.cho_do_id
     JOIN bai_xe b
       ON b.id = cd.bai_xe_id
     JOIN nguoi_dung nd
       ON nd.id = dc.nguoi_dung_id
     LEFT JOIN bang_gia bg
       ON bg.bai_xe_id = cd.bai_xe_id
      AND bg.loai_xe = x.loai_xe
     ${where}
     ORDER BY dc.id DESC`,
    params,
  );

  res.json(rows);
}));

// =========================================
// POST /api/dat-cho
// Đặt một phương tiện
// =========================================

router.post('/', boc(async (req, res) => {
  const { id, vai_tro: vaiTro } = req.nguoiDung;

  const xeId = batBuocSoNguyen(
    req.body.xe_id,
    'xe_id',
  );

  const choId = batBuocSoNguyen(
    req.body.cho_do_id,
    'cho_do_id',
  );

  const batDau = batBuocThoiGian(
    req.body.bat_dau,
    'bat_dau',
  );

  const hetHan = batBuocThoiGian(
    req.body.het_han,
    'het_han',
  );

  if (hetHan <= batDau) {
    throw new HttpError(
      400,
      'het_han phải sau bat_dau',
    );
  }

  const datCho = await giaoDich(async (client) => {
    const { rows: xeRows } = await client.query(
      `SELECT id, nguoi_dung_id, loai_xe
         FROM xe
        WHERE id = $1
        FOR UPDATE`,
      [xeId],
    );

    const xe = xeRows[0];

    if (!xe) {
      throw new HttpError(
        404,
        'Không tìm thấy xe',
      );
    }

    if (
      vaiTro === 'khach_hang' &&
      Number(xe.nguoi_dung_id) !== Number(id)
    ) {
      throw new HttpError(
        403,
        'Đây không phải xe của bạn',
      );
    }

    const { rows: choRows } = await client.query(
      `SELECT id, bai_xe_id, loai_xe, trang_thai
         FROM cho_do
        WHERE id = $1
        FOR UPDATE`,
      [choId],
    );

    const cho = choRows[0];

    if (!cho) {
      throw new HttpError(
        404,
        'Không tìm thấy chỗ đỗ',
      );
    }

    if (cho.loai_xe !== xe.loai_xe) {
      throw new HttpError(
        400,
        'Chỗ đỗ không phù hợp loại xe',
      );
    }

    if (cho.trang_thai !== 'trong') {
      throw new HttpError(
        409,
        'Chỗ đỗ này không còn trống',
      );
    }

    // Kiểm tra bảng giá trước khi tạo đơn.
    await kiemTraBangGia(
      client,
      cho.bai_xe_id,
      xe.loai_xe,
    );

    const { rows } = await client.query(
      `INSERT INTO dat_cho (
         nguoi_dung_id,
         xe_id,
         cho_do_id,
         bat_dau,
         het_han
       )
       VALUES ($1, $2, $3, $4, $5)
       RETURNING id`,
      [
        xe.nguoi_dung_id,
        xeId,
        choId,
        batDau,
        hetHan,
      ],
    );

    await client.query(
      `UPDATE cho_do
          SET trang_thai = 'da_dat'
        WHERE id = $1`,
      [choId],
    );

    return rows[0].id;
  });

  const ketQua = await layThongTinDatCho(
    pool,
    datCho,
  );

  res.status(201).json(ketQua);
}));

// =========================================
// POST /api/dat-cho/nhieu-xe
// Đặt nhiều phương tiện trong một transaction
// =========================================

router.post('/nhieu-xe', boc(async (req, res) => {
  const { id, vai_tro: vaiTro } = req.nguoiDung;

  const baiXeId = batBuocSoNguyen(
    req.body.bai_xe_id,
    'bai_xe_id',
  );

  const xeIds = req.body.xe_ids;

  if (!Array.isArray(xeIds) || xeIds.length === 0) {
    throw new HttpError(
      400,
      'Vui lòng chọn ít nhất một phương tiện',
    );
  }

  if (
    xeIds.some(
      (xeId) =>
        !Number.isInteger(Number(xeId)) ||
        Number(xeId) <= 0,
    )
  ) {
    throw new HttpError(
      400,
      'Danh sách xe không hợp lệ',
    );
  }

  const danhSachXeIds = xeIds.map(Number);

  if (
    new Set(danhSachXeIds).size !==
    danhSachXeIds.length
  ) {
    throw new HttpError(
      400,
      'Danh sách phương tiện bị trùng',
    );
  }

  if (danhSachXeIds.length > 20) {
    throw new HttpError(
      400,
      'Mỗi lần chỉ được đặt tối đa 20 xe',
    );
  }

  const batDau = batBuocThoiGian(
    req.body.bat_dau,
    'bat_dau',
  );

  const hetHan = batBuocThoiGian(
    req.body.het_han,
    'het_han',
  );

  if (hetHan <= batDau) {
    throw new HttpError(
      400,
      'het_han phải sau bat_dau',
    );
  }

  const danhSachDatCho = await giaoDich(async (client) => {
    // Kiểm tra bãi xe tồn tại.
    const { rows: baiXeRows } = await client.query(
      `SELECT id
         FROM bai_xe
        WHERE id = $1`,
      [baiXeId],
    );

    if (!baiXeRows[0]) {
      throw new HttpError(
        404,
        'Không tìm thấy bãi xe',
      );
    }

    // Khóa tất cả xe theo thứ tự ID.
    const { rows: xeRows } = await client.query(
      `SELECT id, nguoi_dung_id, loai_xe
         FROM xe
        WHERE id = ANY($1::int[])
        ORDER BY id
        FOR UPDATE`,
      [danhSachXeIds],
    );

    if (xeRows.length !== danhSachXeIds.length) {
      throw new HttpError(
        404,
        'Có phương tiện không tồn tại',
      );
    }

    // Kiểm tra quyền sở hữu.
    for (const xe of xeRows) {
      if (
        vaiTro === 'khach_hang' &&
        Number(xe.nguoi_dung_id) !== Number(id)
      ) {
        throw new HttpError(
          403,
          'Có phương tiện không thuộc tài khoản của bạn',
        );
      }
    }

    // Kiểm tra bảng giá của tất cả loại xe trước.
    for (const xe of xeRows) {
      await kiemTraBangGia(
        client,
        baiXeId,
        xe.loai_xe,
      );
    }

    const ketQua = [];

    // Mỗi xe nhận một chỗ phù hợp loại xe.
    for (const xe of xeRows) {
      const { rows: choRows } = await client.query(
        `SELECT id
           FROM cho_do
          WHERE bai_xe_id = $1
            AND loai_xe = $2
            AND trang_thai = 'trong'
          ORDER BY id
          LIMIT 1
          FOR UPDATE SKIP LOCKED`,
        [baiXeId, xe.loai_xe],
      );

      const cho = choRows[0];

      if (!cho) {
        throw new HttpError(
          409,
          `Bãi xe không còn chỗ trống phù hợp cho xe ${xe.id}`,
        );
      }

      const { rows: datChoRows } = await client.query(
        `INSERT INTO dat_cho (
           nguoi_dung_id,
           xe_id,
           cho_do_id,
           bat_dau,
           het_han
         )
         VALUES ($1, $2, $3, $4, $5)
         RETURNING id`,
        [
          xe.nguoi_dung_id,
          xe.id,
          cho.id,
          batDau,
          hetHan,
        ],
      );

      await client.query(
        `UPDATE cho_do
            SET trang_thai = 'da_dat'
          WHERE id = $1`,
        [cho.id],
      );

      ketQua.push(datChoRows[0].id);
    }

    return ketQua;
  });

  // Lấy đầy đủ thông tin và giá sau khi transaction thành công.
  const danhSachKetQua = [];

  for (const datChoId of danhSachDatCho) {
    const thongTin = await layThongTinDatCho(
      pool,
      datChoId,
    );

    danhSachKetQua.push(thongTin);
  }

  res.status(201).json(danhSachKetQua);
}));

// =========================================
// PATCH /api/dat-cho/nhieu-xe/thanh-toan
// Xác nhận thanh toán nhiều đơn
// =========================================

router.patch(
  '/nhieu-xe/thanh-toan',
  boc(async (req, res) => {
    const { id, vai_tro: vaiTro } = req.nguoiDung;

    const bookingIds = req.body.booking_ids;

    if (
      !Array.isArray(bookingIds) ||
      bookingIds.length === 0
    ) {
      throw new HttpError(
        400,
        'Danh sách đơn đặt chỗ không hợp lệ',
      );
    }

    if (
      bookingIds.some(
        (bookingId) =>
          !Number.isInteger(Number(bookingId)) ||
          Number(bookingId) <= 0,
      )
    ) {
      throw new HttpError(
        400,
        'Mã đặt chỗ không hợp lệ',
      );
    }

    const ids = bookingIds.map(Number);

    if (new Set(ids).size !== ids.length) {
      throw new HttpError(
        400,
        'Danh sách đơn đặt chỗ bị trùng',
      );
    }

    const ketQua = await giaoDich(async (client) => {
      const { rows } = await client.query(
        `SELECT id, nguoi_dung_id, trang_thai
           FROM dat_cho
          WHERE id = ANY($1::int[])
          ORDER BY id
          FOR UPDATE`,
        [ids],
      );

      if (rows.length !== ids.length) {
        throw new HttpError(
          404,
          'Không tìm thấy đầy đủ các đơn đặt chỗ',
        );
      }

      for (const dc of rows) {
        if (
          vaiTro === 'khach_hang' &&
          Number(dc.nguoi_dung_id) !== Number(id)
        ) {
          throw new HttpError(
            403,
            'Có đơn đặt chỗ không thuộc tài khoản của bạn',
          );
        }

        if (dc.trang_thai !== 'da_dat') {
          throw new HttpError(
            409,
            `Đơn đặt chỗ ${dc.id} không còn hiệu lực thanh toán`,
          );
        }
      }

      const { rows: updatedRows } = await client.query(
        `UPDATE dat_cho
            SET trang_thai_thanh_toan = 'da_thanh_toan'
          WHERE id = ANY($1::int[])
            AND trang_thai = 'da_dat'
          RETURNING id`,
        [ids],
      );

      if (updatedRows.length !== ids.length) {
        throw new HttpError(
          409,
          'Không thể xác nhận toàn bộ đơn đặt chỗ',
        );
      }

      return updatedRows.map((row) => row.id);
    });

    const danhSachKetQua = [];

    for (const datChoId of ketQua) {
      const thongTin = await layThongTinDatCho(
        pool,
        datChoId,
      );

      danhSachKetQua.push(thongTin);
    }

    res.json(danhSachKetQua);
  }),
);

// =========================================
// PATCH /api/dat-cho/:id/thanh-toan
// Xác nhận thanh toán một đơn
// =========================================

router.patch(
  '/:id/thanh-toan',
  boc(async (req, res) => {
    const datChoId = layId(req);

    const { id, vai_tro: vaiTro } = req.nguoiDung;

    const { rows } = await query(
      `UPDATE dat_cho
          SET trang_thai_thanh_toan = 'da_thanh_toan'
        WHERE id = $1
          AND trang_thai = 'da_dat'
          AND (
            nguoi_dung_id = $2
            OR $3 IN ('admin', 'nhan_vien')
          )
        RETURNING id`,
      [datChoId, id, vaiTro],
    );

    if (rows[0]) {
      const ketQua = await layThongTinDatCho(
        pool,
        datChoId,
      );

      return res.json(ketQua);
    }

    const { rows: kiemTra } = await query(
      `SELECT nguoi_dung_id, trang_thai
         FROM dat_cho
        WHERE id = $1`,
      [datChoId],
    );

    const datCho = kiemTra[0];

    if (!datCho) {
      throw new HttpError(
        404,
        'Không tìm thấy đặt chỗ',
      );
    }

    if (
      vaiTro === 'khach_hang' &&
      Number(datCho.nguoi_dung_id) !== Number(id)
    ) {
      throw new HttpError(
        403,
        'Đây không phải đặt chỗ của bạn',
      );
    }

    throw new HttpError(
      409,
      'Đặt chỗ này không còn hiệu lực thanh toán',
    );
  }),
);

// =========================================
// PATCH /api/dat-cho/:id/huy
// Hủy đặt chỗ và trả lại chỗ trống
// =========================================

router.patch('/:id/huy', boc(async (req, res) => {
  const datChoId = layId(req);

  const { id, vai_tro: vaiTro } = req.nguoiDung;

  const ketQua = await giaoDich(async (client) => {
    const { rows: dcRows } = await client.query(
      `SELECT *
         FROM dat_cho
        WHERE id = $1
        FOR UPDATE`,
      [datChoId],
    );

    const dc = dcRows[0];

    if (!dc) {
      throw new HttpError(
        404,
        'Không tìm thấy đặt chỗ',
      );
    }

    if (
      vaiTro === 'khach_hang' &&
      Number(dc.nguoi_dung_id) !== Number(id)
    ) {
      throw new HttpError(
        403,
        'Đây không phải đặt chỗ của bạn',
      );
    }

    if (dc.trang_thai !== 'da_dat') {
      throw new HttpError(
        409,
        'Đặt chỗ này không thể hủy nữa',
      );
    }

    const { rows } = await client.query(
      `UPDATE dat_cho
          SET trang_thai = 'da_huy'
        WHERE id = $1
        RETURNING id,
                  trang_thai,
                  trang_thai_thanh_toan`,
      [datChoId],
    );

    await client.query(
      `UPDATE cho_do
          SET trang_thai = 'trong'
        WHERE id = $1
          AND trang_thai = 'da_dat'`,
      [dc.cho_do_id],
    );

    return rows[0];
  });

  res.json(ketQua);
}));

module.exports = router;
