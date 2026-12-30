// =========================================
// GET /api/dat-cho/gia
// LẤY BẢNG GIÁ THEO BÃI XE VÀ PHƯƠNG TIỆN
// =========================================

router.get(
  '/gia',
  boc(async (req, res) => {
    const { id } = req.nguoiDung;

    const baiXeId = batBuocSoNguyen(
      req.query.bai_xe_id,
      'bai_xe_id'
    );

    const xeId = batBuocSoNguyen(
      req.query.xe_id,
      'xe_id'
    );

    // Kiểm tra phương tiện thuộc khách hàng
    const { rows: dsXe } = await query(
      `
      SELECT id, loai_xe
      FROM xe
      WHERE id = $1
        AND nguoi_dung_id = $2
      `,
      [xeId, id]
    );

    if (dsXe.length === 0) {
      throw loi(
        404,
        'Không tìm thấy phương tiện'
      );
    }

    // Lấy bảng giá theo bãi và loại xe
    const { rows: dsGia } = await query(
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
      throw loi(
        404,
        'Bãi xe chưa có bảng giá cho loại xe này'
      );
    }

    const gia = dsGia[0];

    if (
      gia.gia_theo_gio == null ||
      gia.gia_toi_da_ngay == null
    ) {
      throw loi(
        400,
        'Bảng giá gửi xe chưa đầy đủ'
      );
    }

    res.json({
      gia_theo_gio:
        Number(gia.gia_theo_gio),
      gia_toi_da_ngay:
        Number(gia.gia_toi_da_ngay),
    });
  })
);