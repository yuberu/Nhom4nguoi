const express = require('express');
const { randomUUID } = require('crypto');

const router = express.Router();

const pool = require('../config/database');
const { xacThuc } = require('../middleware/authMiddleware');

const {
  HttpError,
  boc,
  layId,
  batBuocSoNguyen,
} = require('../utils/http');

router.use(xacThuc);

// =========================================
// SQL TRẢ DỮ LIỆU ĐẶT CHỖ
// =========================================

const sqlDatCho = `
  SELECT
    d.id,
    d.nguoi_dung_id,
    d.xe_id,
    d.cho_do_id,
    d.bat_dau,
    d.het_han,
    d.trang_thai,
    d.tao_luc,
    d.qr_token,
    d.nhom_dat_cho_id,
    d.trang_thai_thanh_toan,

    b.ten AS ten_bai_xe,

    COALESCE(
      to_jsonb(x)->>'bien_so',
      to_jsonb(x)->>'bien_so_xe',
      ''
    ) AS bien_so,

    c.ma_cho,

    EXTRACT(
      EPOCH FROM (d.het_han - d.bat_dau)
    ) AS thoi_gian_giay,

    CASE
      WHEN g.gia_theo_gio IS NULL
        OR g.gia_toi_da_ngay IS NULL
      THEN NULL

      ELSE
        FLOOR(
          CEIL(
            EXTRACT(
              EPOCH FROM (d.het_han - d.bat_dau)
            ) / 3600
          ) / 24
        ) * g.gia_toi_da_ngay

        +

        LEAST(
          MOD(
            CEIL(
              EXTRACT(
                EPOCH FROM (d.het_han - d.bat_dau)
              ) / 3600
            ),
            24
          ) * g.gia_theo_gio,
          g.gia_toi_da_ngay
        )
    END AS tong_tien

  FROM dat_cho d

  JOIN cho_do c
    ON c.id = d.cho_do_id

  JOIN bai_xe b
    ON b.id = c.bai_xe_id

  JOIN xe x
    ON x.id = d.xe_id

  LEFT JOIN LATERAL (
    SELECT
      gia_theo_gio,
      gia_toi_da_ngay

    FROM bang_gia

    WHERE bai_xe_id = c.bai_xe_id
      AND loai_xe = x.loai_xe

    ORDER BY id DESC
    LIMIT 1
  ) g ON TRUE
`;

// =========================================
// HÀM KIỂM TRA THỜI GIAN
// =========================================

function kiemTraThoiGian(body) {
  const { bat_dau, het_han } = body;

  if (!bat_dau || !het_han) {
    throw new HttpError(
      400,
      'Vui lòng nhập thời gian bắt đầu và kết thúc'
    );
  }

  const batDau = new Date(bat_dau);
  const hetHan = new Date(het_han);

  if (
    Number.isNaN(batDau.getTime()) ||
    Number.isNaN(hetHan.getTime())
  ) {
    throw new HttpError(
      400,
      'Thời gian đặt chỗ không hợp lệ'
    );
  }

  if (hetHan <= batDau) {
    throw new HttpError(
      400,
      'Thời gian kết thúc phải sau thời gian bắt đầu'
    );
  }

  return { batDau, hetHan };
}

// =========================================
// HÀM KIỂM TRA BẢNG GIÁ
// =========================================

async function kiemTraBangGia(
  client,
  baiXeId,
  loaiXe
) {
  const { rows } = await client.query(
    `
    SELECT id
    FROM bang_gia
    WHERE bai_xe_id = $1
      AND loai_xe = $2
      AND gia_theo_gio IS NOT NULL
      AND gia_toi_da_ngay IS NOT NULL
    ORDER BY id DESC
    LIMIT 1
    `,
    [baiXeId, loaiXe]
  );

  if (rows.length === 0) {
    throw new HttpError(
      400,
      'Bãi xe chưa có bảng giá hợp lệ'
    );
  }
}

// =========================================
// 1. GET /api/dat-cho/gia
// =========================================

router.get(
  '/gia',
  boc(async (req, res) => {
    const nguoiDungId = req.nguoiDung.id;

    const baiXeId = batBuocSoNguyen(
      req.query.bai_xe_id,
      'bai_xe_id'
    );

    const xeId = batBuocSoNguyen(
      req.query.xe_id,
      'xe_id'
    );

    const { rows: dsXe } = await pool.query(
      `
      SELECT id, loai_xe
      FROM xe
      WHERE id = $1
        AND nguoi_dung_id = $2
      `,
      [xeId, nguoiDungId]
    );

    if (dsXe.length === 0) {
      throw new HttpError(
        404,
        'Không tìm thấy phương tiện'
      );
    }

    const { rows: dsGia } = await pool.query(
      `
      SELECT
        gia_theo_gio,
        gia_toi_da_ngay
      FROM bang_gia
      WHERE bai_xe_id = $1
        AND loai_xe = $2
      ORDER BY id DESC
      LIMIT 1
      `,
      [baiXeId, dsXe[0].loai_xe]
    );

    if (dsGia.length === 0) {
      throw new HttpError(
        404,
        'Bãi xe chưa có bảng giá cho loại xe này'
      );
    }

    const gia = dsGia[0];

    if (
      gia.gia_theo_gio == null ||
      gia.gia_toi_da_ngay == null
    ) {
      throw new HttpError(
        400,
        'Bảng giá gửi xe chưa đầy đủ'
      );
    }

    return res.json({
      gia_theo_gio: Number(gia.gia_theo_gio),
      gia_toi_da_ngay: Number(gia.gia_toi_da_ngay),
    });
  })
);

// =========================================
// 2. GET /api/dat-cho
// LỊCH SỬ ĐẶT CHỖ
// =========================================

router.get(
  '/',
  boc(async (req, res) => {
    const nguoiDungId = req.nguoiDung.id;

    const { rows } = await pool.query(
      `
      ${sqlDatCho}
      WHERE d.nguoi_dung_id = $1
      ORDER BY d.tao_luc DESC, d.id DESC
      `,
      [nguoiDungId]
    );

    return res.json(rows);
  })
);

// =========================================
// 3. POST /api/dat-cho/nhieu-xe
// ĐẶT NHIỀU PHƯƠNG TIỆN CÙNG LÚC
// =========================================

router.post(
  '/nhieu-xe',
  boc(async (req, res) => {
    const nguoiDungId = req.nguoiDung.id;

    const baiXeId = batBuocSoNguyen(
      req.body.bai_xe_id,
      'bai_xe_id'
    );

    const xeIds = req.body.xe_ids;

    if (!Array.isArray(xeIds) || xeIds.length === 0) {
      throw new HttpError(
        400,
        'Vui lòng chọn ít nhất một phương tiện'
      );
    }

    if (xeIds.length > 20) {
      throw new HttpError(
        400,
        'Mỗi lần chỉ được đặt tối đa 20 phương tiện'
      );
    }

    const danhSachXeId = xeIds.map(
      (id) => batBuocSoNguyen(id, 'xe_id')
    );

    if (
      new Set(danhSachXeId).size !==
      danhSachXeId.length
    ) {
      throw new HttpError(
        400,
        'Danh sách phương tiện bị trùng'
      );
    }

    // Sắp xếp để các transaction khóa xe
    // theo cùng một thứ tự.
    danhSachXeId.sort((a, b) => a - b);

    const { batDau, hetHan } =
      kiemTraThoiGian(req.body);

    const client = await pool.connect();

    try {
      await client.query('BEGIN');

      // Kiểm tra bãi xe
      const { rows: dsBaiXe } = await client.query(
        `
        SELECT id
        FROM bai_xe
        WHERE id = $1
        `,
        [baiXeId]
      );

      if (dsBaiXe.length === 0) {
        throw new HttpError(
          404,
          'Không tìm thấy bãi xe'
        );
      }

      // Khóa tất cả phương tiện của khách
      const { rows: dsXe } = await client.query(
        `
        SELECT id, loai_xe
        FROM xe
        WHERE id = ANY($1::int[])
          AND nguoi_dung_id = $2
        ORDER BY id
        FOR UPDATE
        `,
        [danhSachXeId, nguoiDungId]
      );

      if (dsXe.length !== danhSachXeId.length) {
        throw new HttpError(
          404,
          'Có phương tiện không tồn tại hoặc không thuộc tài khoản của bạn'
        );
      }

      // Kiểm tra tất cả xe đã có đơn
      // đặt chỗ đang hoạt động hay chưa.
      const { rows: donDangHoatDong } =
        await client.query(
          `
          SELECT xe_id
          FROM dat_cho
          WHERE xe_id = ANY($1::int[])
            AND trang_thai = 'da_dat'
            AND het_han > NOW()
          LIMIT 1
          `,
          [danhSachXeId]
        );

      if (donDangHoatDong.length > 0) {
        throw new HttpError(
          409,
          'Có phương tiện đang có đơn đặt chỗ còn hiệu lực'
        );
      }

      // Các xe trong cùng lần đặt có chung mã nhóm.
      const nhomDatChoId = randomUUID();

      const danhSachDonMoi = [];

      // Duyệt từng loại xe theo thứ tự ổn định
      // để giảm nguy cơ deadlock.
      const xeTheoThuTu = [...dsXe].sort(
        (a, b) =>
          a.loai_xe.localeCompare(b.loai_xe) ||
          a.id - b.id
      );

      for (const xe of xeTheoThuTu) {
        // Kiểm tra bảng giá từng loại xe.
        await kiemTraBangGia(
          client,
          baiXeId,
          xe.loai_xe
        );

        // Tìm và khóa một chỗ trống phù hợp.
        // SKIP LOCKED giúp tránh hai giao dịch
        // lấy cùng một chỗ.
        const { rows: dsCho } =
          await client.query(
            `
            SELECT id, ma_cho
            FROM cho_do
            WHERE bai_xe_id = $1
              AND loai_xe = $2
              AND trang_thai = 'trong'
            ORDER BY id
            LIMIT 1
            FOR UPDATE SKIP LOCKED
            `,
            [baiXeId, xe.loai_xe]
          );

        if (dsCho.length === 0) {
          throw new HttpError(
            409,
            'Bãi xe không đủ chỗ trống phù hợp cho tất cả phương tiện'
          );
        }

        const choDo = dsCho[0];

        // Tạo đơn cho từng phương tiện.
        const { rows: donMoi } =
          await client.query(
            `
            INSERT INTO dat_cho (
              nguoi_dung_id,
              xe_id,
              cho_do_id,
              bat_dau,
              het_han,
              trang_thai,
              trang_thai_thanh_toan,
              nhom_dat_cho_id
            )
            VALUES (
              $1,
              $2,
              $3,
              $4,
              $5,
              'da_dat',
              'chua_thanh_toan',
              $6
            )
            RETURNING id
            `,
            [
              nguoiDungId,
              xe.id,
              choDo.id,
              batDau,
              hetHan,
              nhomDatChoId,
            ]
          );

        // Chuyển chỗ đỗ sang đã đặt.
        await client.query(
          `
          UPDATE cho_do
          SET trang_thai = 'da_dat'
          WHERE id = $1
          `,
          [choDo.id]
        );

        danhSachDonMoi.push(donMoi[0].id);
      }

      // Lấy toàn bộ đơn đặt chỗ đầy đủ.
      const { rows: ketQua } =
        await client.query(
          `
          ${sqlDatCho}
          WHERE d.id = ANY($1::int[])
          ORDER BY d.id
          `,
          [danhSachDonMoi]
        );

      if (ketQua.length !== danhSachDonMoi.length) {
        throw new HttpError(
          500,
          'Không thể lấy đầy đủ dữ liệu đặt chỗ'
        );
      }

      await client.query('COMMIT');

      // Trả về danh sách để Flutter đọc
      // bằng hàm createMultipleBookings().
      return res.status(201).json(ketQua);
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  })
);

// =========================================
// 4. POST /api/dat-cho
// ĐẶT MỘT PHƯƠNG TIỆN - GIỮ API CŨ
// =========================================

router.post(
  '/',
  boc(async (req, res) => {
    const nguoiDungId = req.nguoiDung.id;

    const xeId = batBuocSoNguyen(
      req.body.xe_id,
      'xe_id'
    );

    const choDoId = batBuocSoNguyen(
      req.body.cho_do_id,
      'cho_do_id'
    );

    const { batDau, hetHan } =
      kiemTraThoiGian(req.body);

    const client = await pool.connect();

    try {
      await client.query('BEGIN');

      // Khóa xe trước để tránh đặt trùng xe.
      const { rows: dsXe } = await client.query(
        `
        SELECT id, loai_xe
        FROM xe
        WHERE id = $1
          AND nguoi_dung_id = $2
        FOR UPDATE
        `,
        [xeId, nguoiDungId]
      );

      if (dsXe.length === 0) {
        throw new HttpError(
          404,
          'Không tìm thấy phương tiện của bạn'
        );
      }

      // Kiểm tra xe đã có đơn đang hoạt động.
      const { rows: donDangHoatDong } =
        await client.query(
          `
          SELECT id
          FROM dat_cho
          WHERE xe_id = $1
            AND trang_thai = 'da_dat'
            AND het_han > NOW()
          LIMIT 1
          `,
          [xeId]
        );

      if (donDangHoatDong.length > 0) {
        throw new HttpError(
          409,
          'Xe này đang có đơn đặt chỗ còn hiệu lực'
        );
      }

      // Khóa chỗ đỗ.
      const { rows: dsCho } =
        await client.query(
          `
          SELECT
            id,
            bai_xe_id,
            ma_cho,
            loai_xe,
            trang_thai
          FROM cho_do
          WHERE id = $1
          FOR UPDATE
          `,
          [choDoId]
        );

      if (dsCho.length === 0) {
        throw new HttpError(
          404,
          'Không tìm thấy chỗ đỗ'
        );
      }

      const choDo = dsCho[0];

      if (choDo.loai_xe !== dsXe[0].loai_xe) {
        throw new HttpError(
          400,
          'Loại phương tiện không phù hợp với chỗ đỗ'
        );
      }

      if (choDo.trang_thai !== 'trong') {
        throw new HttpError(
          409,
          'Chỗ đỗ này đã được đặt'
        );
      }

      await kiemTraBangGia(
        client,
        choDo.bai_xe_id,
        dsXe[0].loai_xe
      );

      const { rows: donMoi } =
        await client.query(
          `
          INSERT INTO dat_cho (
            nguoi_dung_id,
            xe_id,
            cho_do_id,
            bat_dau,
            het_han,
            trang_thai,
            trang_thai_thanh_toan
          )
          VALUES (
            $1,
            $2,
            $3,
            $4,
            $5,
            'da_dat',
            'chua_thanh_toan'
          )
          RETURNING id
          `,
          [
            nguoiDungId,
            xeId,
            choDoId,
            batDau,
            hetHan,
          ]
        );

      await client.query(
        `
        UPDATE cho_do
        SET trang_thai = 'da_dat'
        WHERE id = $1
        `,
        [choDoId]
      );

      const { rows: ketQua } =
        await client.query(
          `
          ${sqlDatCho}
          WHERE d.id = $1
          `,
          [donMoi[0].id]
        );

      await client.query('COMMIT');

      return res.status(201).json(ketQua[0]);
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  })
);

// =========================================
// 5. PATCH /api/dat-cho/:id/huy
// HỦY MỘT ĐƠN ĐẶT CHỖ
// =========================================

router.patch(
  '/:id/huy',
  boc(async (req, res) => {
    const nguoiDungId = req.nguoiDung.id;

    const datChoId = layId(req.params.id);

    const client = await pool.connect();

    try {
      await client.query('BEGIN');

      const { rows: dsDatCho } =
        await client.query(
          `
          SELECT
            id,
            cho_do_id,
            trang_thai,
            trang_thai_thanh_toan
          FROM dat_cho
          WHERE id = $1
            AND nguoi_dung_id = $2
          FOR UPDATE
          `,
          [datChoId, nguoiDungId]
        );

      if (dsDatCho.length === 0) {
        throw new HttpError(
          404,
          'Không tìm thấy đơn đặt chỗ của bạn'
        );
      }

      const datCho = dsDatCho[0];

      if (datCho.trang_thai === 'da_huy') {
        throw new HttpError(
          400,
          'Đơn đặt chỗ này đã được hủy'
        );
      }

      if (datCho.trang_thai !== 'da_dat') {
        throw new HttpError(
          400,
          'Đơn đặt chỗ này không thể hủy'
        );
      }

      if (
        datCho.trang_thai_thanh_toan ===
        'da_thanh_toan'
      ) {
        throw new HttpError(
          400,
          'Đơn đã thanh toán, chưa hỗ trợ hủy và hoàn tiền'
        );
      }

      await client.query(
        `
        UPDATE dat_cho
        SET trang_thai = 'da_huy'
        WHERE id = $1
        `,
        [datChoId]
      );

      await client.query(
        `
        UPDATE cho_do
        SET trang_thai = 'trong'
        WHERE id = $1
          AND trang_thai = 'da_dat'
        `,
        [datCho.cho_do_id]
      );

      const { rows: ketQua } =
        await client.query(
          `
          ${sqlDatCho}
          WHERE d.id = $1
          `,
          [datChoId]
        );

      await client.query('COMMIT');

      return res.json(ketQua[0]);
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  })
);

// =========================================
// 6. PATCH /api/dat-cho/nhom/:id/thanh-toan
// THANH TOÁN CHUNG NHIỀU PHƯƠNG TIỆN
// =========================================

router.patch(
  '/nhom/:id/thanh-toan',
  boc(async (req, res) => {
    const nguoiDungId = req.nguoiDung.id;
    const nhomId = req.params.id;

    const uuidRegex =
      /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

    if (!uuidRegex.test(nhomId)) {
      throw new HttpError(
        400,
        'Mã nhóm đặt chỗ không hợp lệ'
      );
    }

    const client = await pool.connect();

    try {
      await client.query('BEGIN');

      // Khóa toàn bộ đơn thuộc nhóm.
      const { rows: danhSachDon } =
        await client.query(
          `
          SELECT
            id,
            trang_thai,
            trang_thai_thanh_toan
          FROM dat_cho
          WHERE nhom_dat_cho_id = $1
            AND nguoi_dung_id = $2
          ORDER BY id
          FOR UPDATE
          `,
          [nhomId, nguoiDungId]
        );

      if (danhSachDon.length === 0) {
        throw new HttpError(
          404,
          'Không tìm thấy nhóm đặt chỗ'
        );
      }

      const daThanhToan =
        danhSachDon.every(
          (don) =>
            don.trang_thai_thanh_toan ===
            'da_thanh_toan'
        );

      // Cho phép gọi lại mà không thanh toán hai lần.
      if (!daThanhToan) {
        const hopLe =
          danhSachDon.every(
            (don) =>
              don.trang_thai === 'da_dat' &&
              don.trang_thai_thanh_toan ===
                'chua_thanh_toan'
          );

        if (!hopLe) {
          throw new HttpError(
            409,
            'Nhóm có đơn không hợp lệ, đã hủy hoặc đã thanh toán riêng'
          );
        }

        await client.query(
          `
          UPDATE dat_cho
          SET trang_thai_thanh_toan =
            'da_thanh_toan'
          WHERE nhom_dat_cho_id = $1
            AND nguoi_dung_id = $2
          `,
          [nhomId, nguoiDungId]
        );
      }

      const { rows: ketQua } =
        await client.query(
          `
          ${sqlDatCho}
          WHERE d.nhom_dat_cho_id = $1
            AND d.nguoi_dung_id = $2
          ORDER BY d.id
          `,
          [nhomId, nguoiDungId]
        );

      await client.query('COMMIT');

      return res.json(ketQua);
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  })
);

// =========================================
// 7. PATCH /api/dat-cho/:id/thanh-toan
// THANH TOÁN MÔ PHỎNG MỘT ĐƠN
// =========================================

router.patch(
  '/:id/thanh-toan',
  boc(async (req, res) => {
    const nguoiDungId = req.nguoiDung.id;

    const datChoId = layId(req.params.id);

    const { rows } = await pool.query(
      `
      UPDATE dat_cho
      SET trang_thai_thanh_toan =
        'da_thanh_toan'
      WHERE id = $1
        AND nguoi_dung_id = $2
        AND trang_thai = 'da_dat'
        AND trang_thai_thanh_toan =
          'chua_thanh_toan'
      RETURNING id
      `,
      [datChoId, nguoiDungId]
    );

    if (rows.length === 0) {
      throw new HttpError(
        400,
        'Đơn không hợp lệ hoặc đã được thanh toán'
      );
    }

    const { rows: ketQua } =
      await pool.query(
        `
        ${sqlDatCho}
        WHERE d.id = $1
          AND d.nguoi_dung_id = $2
        `,
        [datChoId, nguoiDungId]
      );

    return res.json(ketQua[0]);
  })
);

module.exports = router;