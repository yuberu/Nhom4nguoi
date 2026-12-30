// =========================================
// TÍNH TIỀN GỬI XE THÔNG THƯỜNG
// =========================================
//
// Quy tắc:
// - Làm tròn lên theo giờ, tối thiểu 1 giờ.
// - Mỗi 24 giờ tính theo giá tối đa của ngày.
// - Phần giờ lẻ không vượt quá giá tối đa ngày.

function tinhTien({
  gioVao,
  gioRa,
  giaTheoGio,
  giaToiDaNgay,
}) {
  if (gioVao == null || gioRa == null) {
    throw new Error('Thiếu thời gian gửi xe');
  }

  const vao = new Date(gioVao);
  const ra = new Date(gioRa);

  if (
    !Number.isFinite(vao.getTime()) ||
    !Number.isFinite(ra.getTime()) ||
    ra < vao
  ) {
    throw new Error('Thời gian gửi xe không hợp lệ');
  }

  const hopLe = (v) =>
    (typeof v === 'number' || typeof v === 'string') &&
    String(v).trim() !== '' &&
    Number.isFinite(Number(v)) &&
    Number(v) >= 0;

  if (!hopLe(giaTheoGio) || !hopLe(giaToiDaNgay)) {
    throw new Error('Giá gửi xe không hợp lệ');
  }

  const soGio = Math.max(
    1,
    Math.ceil((ra - vao) / 3600000)
  );

  const soNgay = Math.floor(soGio / 24);
  const gioLe = soGio % 24;

  const soTien =
    soNgay * Number(giaToiDaNgay) +
    Math.min(
      gioLe * Number(giaTheoGio),
      Number(giaToiDaNgay)
    );

  return {
    soGio,
    soTien,
  };
}

// =========================================
// TÍNH TỔNG TIỀN VÉ THÁNG
// =========================================
//
// Hỗ trợ đăng ký từ 1 đến 12 tháng.
//
// Tổng tiền = số tháng × giá theo tháng.

function tinhTienVeThang({
  soThang,
  giaTheoThang,
}) {
  if (
    !Number.isInteger(soThang) ||
    soThang < 1 ||
    soThang > 12
  ) {
    throw new Error('Số tháng phải từ 1 đến 12');
  }

  if (
    giaTheoThang == null ||
    String(giaTheoThang).trim() === '' ||
    !Number.isFinite(Number(giaTheoThang)) ||
    Number(giaTheoThang) < 0
  ) {
    throw new Error('Giá vé tháng không hợp lệ');
  }

  giaTheoThang = Number(giaTheoThang);

  const soTien = soThang * giaTheoThang;

  return {
    soThang,
    giaTheoThang,
    soTien,
  };
}

// =========================================
// EXPORT
// =========================================

module.exports = {
  tinhTien,
  tinhTienVeThang,
};