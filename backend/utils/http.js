class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.name = 'HttpError';
    this.status = status;
  }
}

// Danh sách loại xe
const LOAI_XE = [
  'xe_may',
  'o_to',
  'xe_dap',
];

// Xử lý lỗi của các hàm async
function boc(fn) {
  return (req, res, next) => {
    Promise.resolve(fn(req, res, next)).catch(next);
  };
}

// Kiểm tra ID
function layId(value, ten = 'id') {
  if (value && typeof value === 'object') {
    value = value.params?.id;
  }

  const number = Number(value);

  if (!Number.isInteger(number) || number <= 0) {
    throw new HttpError(
      400,
      `${ten} phải là số nguyên dương`,
    );
  }

  return number;
}

// Kiểm tra giá trị trong danh sách cho phép
function batBuocTrongDanhSach(
  value,
  danhSach,
  ten = 'Giá trị',
) {
  if (!Array.isArray(danhSach)) {
    throw new Error(
      `Danh sách kiểm tra của ${ten} chưa được cấu hình`,
    );
  }

  if (!danhSach.includes(value)) {
    throw new HttpError(
      400,
      `${ten} chỉ nhận: ${danhSach.join(', ')}`,
    );
  }

  return value;
}

// Kiểm tra số nguyên dương
function batBuocSoNguyen(value, ten = 'Giá trị') {
  return layId(value, ten);
}

// Kiểm tra số không âm
function batBuocSoKhongAm(value, ten = 'Giá trị') {
  if (
    value === undefined ||
    value === null ||
    value === '' ||
    typeof value === 'boolean'
  ) {
    throw new HttpError(400, `Vui lòng nhập ${ten}`);
  }

  const number = Number(value);

  if (!Number.isFinite(number) || number < 0) {
    throw new HttpError(
      400,
      `${ten} phải là số không âm`,
    );
  }

  return number;
}

// Kiểm tra thời gian
function batBuocThoiGian(value, ten = 'Thời gian') {
  if (!value) {
    throw new HttpError(400, `Vui lòng nhập ${ten}`);
  }

  const date = new Date(value);

  if (Number.isNaN(date.getTime())) {
    throw new HttpError(400, `${ten} không hợp lệ`);
  }

  return date;
}

// Kiểm tra chuỗi ký tự
function batBuocChuoi(value, ten, min, max) {
  if (typeof value !== 'string') {
    throw new HttpError(400, `Vui lòng nhập ${ten}`);
  }

  const chuoi = value.trim();

  if (chuoi.length < min || chuoi.length > max) {
    throw new HttpError(
      400,
      `${ten} phải từ ${min} đến ${max} ký tự`,
    );
  }

  return chuoi;
}

module.exports = {
  HttpError,
  boc,
  layId,
  LOAI_XE,
  batBuocChuoi,
  batBuocTrongDanhSach,
  batBuocSoNguyen,
  batBuocSoKhongAm,
  batBuocThoiGian,
};