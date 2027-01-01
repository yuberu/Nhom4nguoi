import 'json_utils.dart';

class Booking {
  const Booking({
    required this.id,
    required this.lotName,
    required this.plate,
    required this.hours,
    required this.totalPrice,
    required this.status,
    this.slotName = '',
    this.createdAt,
    this.startAt,
    this.endAt,
    this.bookingCode,
    this.paymentStatus = 'chua_thanh_toan',
    this.paymentCode,
    this.paymentQrUrl,
    this.paymentExpiresAt,
  });

  final int id;

  final String lotName;

  final String plate;

  final int hours;

  // Tổng tiền do backend tính toán.
  final double totalPrice;

  final String status;

  final String slotName;

  final DateTime? createdAt;

  final DateTime? startAt;

  final DateTime? endAt;

  final String? bookingCode;

  final String paymentStatus;

  final String? paymentCode;

  final String? paymentQrUrl;

  final DateTime? paymentExpiresAt;

  // =========================================
  // TRẠNG THÁI ĐẶT CHỖ
  // =========================================

  String get statusLabel {
    switch (status) {
      case 'da_dat':
      case 'active':
        return 'Đã đặt chỗ';

      case 'cho_thanh_toan':
        return 'Chờ thanh toán';

      case 'cho_xac_nhan':
      case 'dang_cho':
        return 'Chờ xác nhận';

      case 'da_xac_nhan':
        return 'Đã xác nhận';

      case 'completed':
        return 'Hoàn thành';

      case 'cancelled':
        return 'Đã hủy';

      case 'het_han':
        return 'Đã hết hạn';

      default:
        return status;
    }
  }

  // =========================================
  // TRẠNG THÁI THANH TOÁN
  // =========================================

  String get paymentStatusLabel {
    switch (paymentStatus) {
      case 'da_thanh_toan':
        return 'Đã thanh toán';

      case 'chua_thanh_toan':
        return 'Chưa thanh toán';

      case 'het_han':
        return 'Hết hạn thanh toán';

      case 'hoan_tien':
        return 'Đã hoàn tiền';

      default:
        return paymentStatus;
    }
  }

  // =========================================
  // KIỂM TRA CÓ THỂ THANH TOÁN
  // =========================================

  bool get canPay {
  return (status == 'da_dat' ||
          status == 'active' ||
          status == 'cho_thanh_toan') &&
      paymentStatus == 'chua_thanh_toan';
}

  // =========================================
  // KIỂM TRA CÓ THỂ HỦY ĐẶT CHỖ
  // =========================================

  bool get canCancel {
    return status == 'da_dat' ||
        status == 'active' ||
        status == 'cho_xac_nhan' ||
        status == 'da_xac_nhan';
  }

  // =========================================
  // CHUYỂN JSON THÀNH BOOKING
  // =========================================

  factory Booking.fromJson(Map<String, dynamic> json) {
    // Thời gian bắt đầu đặt chỗ.
    final startAt = _parseDate(
      json['bat_dau'] ?? json['thoi_gian_bat_dau'] ?? json['start_at'],
    );

    // Thời gian kết thúc đặt chỗ.
    final endAt = _parseDate(
      json['het_han'] ?? json['thoi_gian_ket_thuc'] ?? json['end_at'],
    );

    // Thời gian tạo đơn.
    final createdAt = _parseDate(
      json['tao_luc'] ?? json['ngay_tao'] ?? json['created_at'],
    );

    // =====================================
    // TÍNH SỐ GIỜ
    // =====================================

    // Tự tính số giờ nếu backend
    // không trả về trường so_gio.
    var calculatedHours = 0;

    if (startAt != null && endAt != null) {
      final minutes = endAt.difference(startAt).inMinutes;

      if (minutes > 0) {
        calculatedHours = (minutes / 60).ceil();
      }
    }

    final rawHours = toInt(json['so_gio'] ?? json['hours']);

    // =====================================
    // CHUẨN HÓA TRẠNG THÁI ĐẶT CHỖ
    // =====================================

    final rawStatus = (toStr(json['trang_thai'] ?? json['status']) ?? 'da_dat')
        .toLowerCase();

    final normalizedStatus = switch (rawStatus) {
      'da_dat' || 'booked' => 'da_dat',

      'da_huy' || 'cancelled' || 'canceled' => 'cancelled',

      'hoan_thanh' || 'da_hoan_thanh' || 'completed' => 'completed',

      'dang_cho' || 'cho_xac_nhan' => 'cho_xac_nhan',

      'cho_thanh_toan' || 'pending_payment' => 'cho_thanh_toan',

      'dang_giu_cho' || 'active' => 'active',

      'da_xac_nhan' || 'confirmed' => 'da_xac_nhan',

      'het_han' || 'expired' => 'het_han',

      _ => rawStatus,
    };

    // =====================================
    // CHUẨN HÓA TRẠNG THÁI THANH TOÁN
    // =====================================

    final explicitPaymentStatus = toStr(
      json['trang_thai_thanh_toan'] ?? json['payment_status'],
    );

    final normalizedPaymentStatus = switch (explicitPaymentStatus
        ?.toLowerCase()) {
      'da_thanh_toan' || 'paid' => 'da_thanh_toan',

      'het_han' || 'expired' => 'het_han',

      'hoan_tien' || 'refunded' => 'hoan_tien',

      'chua_thanh_toan' || 'unpaid' => 'chua_thanh_toan',

      _ => 'chua_thanh_toan',
    };

    // =====================================
    // TỔNG TIỀN TỪ BACKEND
    // =====================================

    final totalPrice = toDouble(
      json['tong_tien'] ??
          json['total_price'] ??
          json['gia_tien'] ??
          json['gia'],
    );

    // =====================================
    // TẠO ĐỐI TƯỢNG BOOKING
    // =====================================

    return Booking(
      id: toInt(json['id']),

      lotName:
          toStr(json['ten_bai'] ?? json['ten_bai_xe'] ?? json['lot_name']) ??
          '',

      plate:
          toStr(json['bien_so'] ?? json['bien_so_xe'] ?? json['plate']) ?? '',

      slotName: toStr(json['ma_cho'] ?? json['slot_name']) ?? '',

      hours: rawHours > 0 ? rawHours : calculatedHours,

      totalPrice: totalPrice,

      status: normalizedStatus,

      createdAt: createdAt,

      startAt: startAt,

      endAt: endAt,

      bookingCode: toStr(json['ma_dat_cho'] ?? json['booking_code']),

      paymentStatus: normalizedPaymentStatus,

      paymentCode: toStr(json['ma_thanh_toan'] ?? json['payment_code']),

      paymentQrUrl: toStr(json['qr_url'] ?? json['payment_qr_url']),

      paymentExpiresAt: _parseDate(
        json['han_thanh_toan'] ?? json['payment_expires_at'],
      ),
    );
  }

  // =========================================
  // HỖ TRỢ CHUYỂN ĐỔI THỜI GIAN
  // =========================================

  static DateTime? _parseDate(dynamic value) {
    if (value == null) {
      return null;
    }

    return DateTime.tryParse(value.toString())?.toLocal();
  }
}
