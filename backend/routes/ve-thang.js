const router = require('express').Router();

const { query, giaoDich } = require('../db');
const { xacThuc } = require('../middleware/authMiddleware');
const { tinhTienVeThang } = require('../utils/tinhtien');

const {
  HttpError,
  boc,
  layId,
  batBuocSoNguyen,
  batBuocTrongDanhSach,
} = require('../utils/http');

router.use(xacThuc);

const PHUONG_THUC = [
  'tien_mat',
  'chuyen_khoan',
  'vi_dien_tu',
];

const laQuanLy = (vaiTro) =>
  ['admin', 'nhan_vien'].includes(vaiTro);

// =========================================
// GET /api/ve-thang/gia
// Lấy đơn giá vé tháng
// =========================================

router.get(
  '/gia',
  boc(async (req, res) => {
    const {
      id,
      vai_tro: vaiTro,
    } = req.nguoiDung;

    const xeId = batBuocSoNguyen(
      req.query.xe_id,
      'xe_id'
    );

    const baiXeId = batBuocSoNguyen(
      req.query.bai_xe_id,
      'bai_xe_id'
    );

    const { rows: xeRows } = await query(
      `
        SELECT
          id,
          nguoi_dung_id,
          loai_xe
        FROM xe
        WHERE id = $1
      `,
      [xeId]
    );

    const xe = xeRows[0];

    if (!xe) {
      throw new HttpError(
        404,
        'Không tìm thấy xe'
      );
    }

    if (
      !laQuanLy(vaiTro) &&
      xe.nguoi_dung_id !== id
    ) {
      throw new HttpError(
        403,
        'Đây không phải xe của bạn'
      );
    }

    const { rows: giaRows } = await query(
      `
        SELECT gia_ve_thang
        FROM bang_gia
        WHERE bai_xe_id = $1
          AND loai_xe = $2
        ORDER BY id DESC
        LIMIT 1
      `,
      [baiXeId, xe.loai_xe]
    );

    if (!giaRows[0]) {
      throw new HttpError(
        404,
        'Bãi chưa có bảng giá cho loại xe này'
      );
    }

    if (giaRows[0].gia_ve_thang == null) {
      throw new HttpError(
        400,
        'Bãi chưa thiết lập giá vé tháng'
      );
    }

    const donGia = Number(
      giaRows[0].gia_ve_thang
    );

    if (!Number.isFinite(donGia) || donGia < 0) {
      throw new HttpError(
        400,
        'Giá vé tháng không hợp lệ'
      );
    }

    res.json({
      xe_id: xeId,
      bai_xe_id: baiXeId,
      loai_xe: xe.loai_xe,
      don_gia: donGia,
    });
  })
);

// =========================================
// GET /api/ve-thang
// Lấy danh sách vé tháng
// =========================================

router.get(
  '/',
  boc(async (req, res) => {
    const {
      id,
      vai_tro: vaiTro,
    } = req.nguoiDung;

    const params = [];
    let loc = '';

    if (!laQuanLy(vaiTro)) {
      params.push(id);
      loc = 'WHERE x.nguoi_dung_id = $1';
    }

    const { rows } = await query(
      `
        SELECT
          v.id,
          v.xe_id,
          v.bai_xe_id,
          v.ngay_bat_dau,
          v.ngay_het_han,
          v.gia,

          CASE
            WHEN v.trang_thai = 'hieu_luc'
              AND v.ngay_het_han <= CURRENT_DATE
            THEN 'het_han'
            ELSE v.trang_thai
          END AS trang_thai,

          x.bien_so,
          b.ten AS ten_bai,

          CASE
            WHEN v.trang_thai = 'hieu_luc'
            THEN GREATEST(
              v.ngay_het_han - CURRENT_DATE,
              0
            )
            ELSE 0
          END AS so_ngay_con_lai

        FROM ve_thang v

        JOIN xe x
          ON x.id = v.xe_id

        JOIN bai_xe b
          ON b.id = v.bai_xe_id

        ${loc}

        ORDER BY v.id DESC
      `,
      params
    );

    res.json(rows);
  })
);

// =========================================
// POST /api/ve-thang
// Đăng ký vé tháng
// =========================================

router.post(
  '/',
  boc(async (req, res) => {
    const {
      id,
      vai_tro: vaiTro,
    } = req.nguoiDung;

    const quanLy = laQuanLy(vaiTro);

    const xeId = batBuocSoNguyen(
      req.body.xe_id,
      'xe_id'
    );

    const baiXeId = batBuocSoNguyen(
      req.body.bai_xe_id,
      'bai_xe_id'
    );

    const soThang =
      req.body.so_thang === undefined
        ? 1
        : batBuocSoNguyen(
            req.body.so_thang,
            'so_thang'
          );

    if (soThang < 1 || soThang > 12) {
      throw new HttpError(
        400,
        'Số tháng phải từ 1 đến 12'
      );
    }

    const phuongThuc = batBuocTrongDanhSach(
      req.body.phuong_thuc || 'chuyen_khoan',
      PHUONG_THUC,
      'phuong_thuc'
    );

    const ve = await giaoDich(
      async (client) => {
        const { rows: xeRows } =
          await client.query(
            `
              SELECT
                id,
                nguoi_dung_id,
                loai_xe
              FROM xe
              WHERE id = $1
              FOR UPDATE
            `,
            [xeId]
          );

        const xe = xeRows[0];

        if (!xe) {
          throw new HttpError(
            404,
            'Không tìm thấy xe'
          );
        }

        if (
          !quanLy &&
          xe.nguoi_dung_id !== id
        ) {
          throw new HttpError(
            403,
            'Đây không phải xe của bạn'
          );
        }

        const { rows: giaRows } =
          await client.query(
            `
              SELECT gia_ve_thang
              FROM bang_gia
              WHERE bai_xe_id = $1
                AND loai_xe = $2
              ORDER BY id DESC
              LIMIT 1
            `,
            [baiXeId, xe.loai_xe]
          );

        const gia = giaRows[0];

        if (!gia) {
          throw new HttpError(
            404,
            'Bãi chưa có bảng giá cho loại xe này'
          );
        }

        if (gia.gia_ve_thang == null) {
          throw new HttpError(
            400,
            'Bãi chưa thiết lập giá vé tháng'
          );
        }

        const dangCo = await client.query(
          `
            SELECT id
            FROM ve_thang
            WHERE xe_id = $1
              AND bai_xe_id = $2
              AND trang_thai = 'hieu_luc'
              AND ngay_het_han > CURRENT_DATE
          `,
          [xeId, baiXeId]
        );

        if (dangCo.rowCount > 0) {
          throw new HttpError(
            409,
            'Xe này đang có vé tháng còn hiệu lực ở bãi này'
          );
        }

        // Tính tổng tiền đăng ký

        const { soTien: tong } =
          tinhTienVeThang({
            soThang,
            giaTheoThang:
              gia.gia_ve_thang,
          });

        // Lưu vé tháng

        const { rows } = await client.query(
          `
            INSERT INTO ve_thang (
              xe_id,
              bai_xe_id,
              ngay_bat_dau,
              ngay_het_han,
              gia
            )
            VALUES (
              $1,
              $2,
              CURRENT_DATE,
              (
                CURRENT_DATE
                + $3::int * INTERVAL '1 month'
              )::date,
              $4
            )
            RETURNING
              id,
              xe_id,
              bai_xe_id,
              ngay_bat_dau,
              ngay_het_han,
              gia,
              trang_thai
          `,
          [
            xeId,
            baiXeId,
            soThang,
            tong,
          ]
        );

        const veMoi = rows[0];

        // Giữ nguyên cách lưu thanh toán hiện tại

        if (tong > 0) {
          await client.query(
            `
              INSERT INTO thanh_toan (
                ve_thang_id,
                so_tien,
                phuong_thuc
              )
              VALUES ($1, $2, $3)
            `,
            [
              veMoi.id,
              tong,
              phuongThuc,
            ]
          );
        }

        return {
          ...veMoi,
          so_thang: soThang,
          tong_tien: tong,
        };
      }
    );

    res.status(201).json(ve);
  })
);

// =========================================
// PATCH /api/ve-thang/:id/gia-han
// Gia hạn vé tháng
// =========================================

router.patch(
  '/:id/gia-han',
  boc(async (req, res) => {
    const veId = layId(req);

    const {
      id,
      vai_tro: vaiTro,
    } = req.nguoiDung;

    const quanLy = laQuanLy(vaiTro);

    const soThang =
      req.body.so_thang === undefined
        ? 1
        : batBuocSoNguyen(
            req.body.so_thang,
            'so_thang'
          );

    if (soThang < 1 || soThang > 12) {
      throw new HttpError(
        400,
        'Số tháng phải từ 1 đến 12'
      );
    }

    const phuongThuc = batBuocTrongDanhSach(
      req.body.phuong_thuc || 'chuyen_khoan',
      PHUONG_THUC,
      'phuong_thuc'
    );

    const veGiaHan = await giaoDich(
      async (client) => {
        const { rows: timVe } =
          await client.query(
            `
              SELECT xe_id
              FROM ve_thang
              WHERE id = $1
            `,
            [veId]
          );

        if (!timVe[0]) {
          throw new HttpError(
            404,
            'Không tìm thấy vé tháng'
          );
        }

        const { rows: xeRows } =
          await client.query(
            `
              SELECT
                id,
                nguoi_dung_id,
                loai_xe
              FROM xe
              WHERE id = $1
              FOR UPDATE
            `,
            [timVe[0].xe_id]
          );

        const xe = xeRows[0];

        if (!xe) {
          throw new HttpError(
            404,
            'Không tìm thấy xe'
          );
        }

        if (
          !quanLy &&
          xe.nguoi_dung_id !== id
        ) {
          throw new HttpError(
            403,
            'Đây không phải vé của bạn'
          );
        }

        const { rows: veRows } =
          await client.query(
            `
              SELECT
                id,
                xe_id,
                bai_xe_id,
                trang_thai,
                ngay_het_han
              FROM ve_thang
              WHERE id = $1
              FOR UPDATE
            `,
            [veId]
          );

        const ve = veRows[0];

        if (!ve) {
          throw new HttpError(
            404,
            'Không tìm thấy vé tháng'
          );
        }

        if (ve.trang_thai === 'da_huy') {
          throw new HttpError(
            400,
            'Vé đã hủy không thể gia hạn'
          );
        }

        const veKhac = await client.query(
          `
            SELECT id
            FROM ve_thang
            WHERE xe_id = $1
              AND bai_xe_id = $2
              AND id <> $3
              AND trang_thai = 'hieu_luc'
              AND ngay_het_han > CURRENT_DATE
          `,
          [
            ve.xe_id,
            ve.bai_xe_id,
            veId,
          ]
        );

        if (veKhac.rowCount > 0) {
          throw new HttpError(
            409,
            'Xe này đã có vé khác còn hiệu lực ở bãi này'
          );
        }

        const { rows: giaRows } =
          await client.query(
            `
              SELECT gia_ve_thang
              FROM bang_gia
              WHERE bai_xe_id = $1
                AND loai_xe = $2
              ORDER BY id DESC
              LIMIT 1
            `,
            [
              ve.bai_xe_id,
              xe.loai_xe,
            ]
          );

        if (!giaRows[0]) {
          throw new HttpError(
            404,
            'Bãi chưa có bảng giá cho loại xe này'
          );
        }

        if (giaRows[0].gia_ve_thang == null) {
          throw new HttpError(
            400,
            'Bãi chưa thiết lập giá vé tháng'
          );
        }

        // Tính tổng tiền gia hạn

        const { soTien: tong } =
          tinhTienVeThang({
            soThang,
            giaTheoThang:
              giaRows[0].gia_ve_thang,
          });

        const { rows: capNhat } =
          await client.query(
            `
              UPDATE ve_thang

              SET
                ngay_het_han = (
                  GREATEST(
                    ngay_het_han,
                    CURRENT_DATE
                  )
                  + $2::int * INTERVAL '1 month'
                )::date,

                gia = $3,

                trang_thai = 'hieu_luc'

              WHERE id = $1

              RETURNING
                id,
                xe_id,
                bai_xe_id,
                ngay_bat_dau,
                ngay_het_han,
                gia,
                trang_thai
            `,
            [
              veId,
              soThang,
              tong,
            ]
          );

        if (tong > 0) {
          await client.query(
            `
              INSERT INTO thanh_toan (
                ve_thang_id,
                so_tien,
                phuong_thuc
              )
              VALUES ($1, $2, $3)
            `,
            [
              veId,
              tong,
              phuongThuc,
            ]
          );
        }

        return {
          ...capNhat[0],
          so_thang: soThang,
          tong_tien: tong,
        };
      }
    );

    res.json({
      thongBao: 'Gia hạn vé tháng thành công',
      ve: veGiaHan,
    });
  })
);

// =========================================
// PATCH /api/ve-thang/:id/huy
// Hủy vé tháng
// =========================================

router.patch(
  '/:id/huy',
  boc(async (req, res) => {
    const veId = layId(req);

    const {
      id: nguoiDungId,
      vai_tro: vaiTro,
    } = req.nguoiDung;

    const quanLy = laQuanLy(vaiTro);

    const veDaHuy = await giaoDich(
      async (client) => {
        const { rows: timVe } =
          await client.query(
            `
              SELECT xe_id
              FROM ve_thang
              WHERE id = $1
            `,
            [veId]
          );

        if (!timVe[0]) {
          throw new HttpError(
            404,
            'Không tìm thấy vé tháng'
          );
        }

        const { rows: xeRows } =
          await client.query(
            `
              SELECT
                id,
                nguoi_dung_id
              FROM xe
              WHERE id = $1
              FOR UPDATE
            `,
            [timVe[0].xe_id]
          );

        const xe = xeRows[0];

        if (!xe) {
          throw new HttpError(
            404,
            'Không tìm thấy xe'
          );
        }

        if (
          !quanLy &&
          xe.nguoi_dung_id !== nguoiDungId
        ) {
          throw new HttpError(
            403,
            'Bạn không có quyền hủy vé này'
          );
        }

        const { rows: veRows } =
          await client.query(
            `
              SELECT
                id,
                trang_thai,
                ngay_het_han
              FROM ve_thang
              WHERE id = $1
              FOR UPDATE
            `,
            [veId]
          );

        const ve = veRows[0];

        if (!ve) {
          throw new HttpError(
            404,
            'Không tìm thấy vé tháng'
          );
        }

        if (ve.trang_thai === 'da_huy') {
          throw new HttpError(
            400,
            'Vé tháng này đã được hủy'
          );
        }

        if (ve.trang_thai !== 'hieu_luc') {
          throw new HttpError(
            400,
            'Vé tháng này không thể hủy'
          );
        }

        const { rows: capNhat } =
          await client.query(
            `
              UPDATE ve_thang

              SET trang_thai = 'da_huy'

              WHERE id = $1
                AND ngay_het_han > CURRENT_DATE

              RETURNING
                id,
                xe_id,
                bai_xe_id,
                ngay_bat_dau,
                ngay_het_han,
                gia,
                trang_thai
            `,
            [veId]
          );

        if (!capNhat[0]) {
          throw new HttpError(
            400,
            'Vé tháng đã hết hạn, không thể hủy'
          );
        }

        return capNhat[0];
      }
    );

    res.json({
      thongBao: 'Hủy vé tháng thành công',
      ve: veDaHuy,
    });
  })
);

// =========================================
// EXPORT ROUTER
// =========================================

module.exports = router;