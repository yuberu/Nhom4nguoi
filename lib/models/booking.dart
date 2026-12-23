
import 'json_utils.dart';

class Booking {
  const Booking({
    required this.id,
    required this.lotName,
    required this.plate,
    required this.hours,
    required this.totalPrice,
    required this.status,
    this.createdAt,
    this.paymentStatus = 'chua_thanh_toan',
    this.paymentCode,
    this.paymentQrUrl,
    this.paymentExpiresAt,
  });

  final int id;
  final String lotName;
  final String plate;
  final int hours;
  final double totalPrice;
  final String status;
  final DateTime? createdAt;

  final String paymentStatus;
  final String? paymentCode;
  final String? paymentQrUrl;
  final DateTime? paymentExpiresAt;

  String get statusLabel {
    switch (status) {
      case 'active':
        return 'Đang giữ chỗ';
      case 'cho_xac_nhan':
      case 'dang_cho':
        return 'Chờ xác nhận';
      case 'da_xac_nhan':
        return 'Đã xác nhận';
      case 'completed':
        return 'Hoàn thành';
      case 'cancelled':
        return 'Đã hủy';
      default:
        return status;
    }
  }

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

  bool get canPay {
    return status != 'cancelled' &&
        paymentStatus == 'chua_thanh_toan' &&
        paymentCode != null &&
        paymentCode!.isNotEmpty &&
        paymentExpiresAt != null &&
        paymentExpiresAt!.isAfter(DateTime.now());
  }

  bool get canCancel {
    return status == 'active' ||
        status == 'da_xac_nhan' ||
        status == 'cho_xac_nhan';
  }

  factory Booking.fromJson(Map<String, dynamic> json) {
    final startAt = DateTime.tryParse(
      toStr(json['thoi_gian_bat_dau']) ?? '',
    );

    final endAt = DateTime.tryParse(
      toStr(json['thoi_gian_ket_thuc']) ?? '',
    );

    var calculatedHours = 0;

    if (startAt != null && endAt != null) {
      final minutes = endAt.difference(startAt).inMinutes;
      if (minutes > 0) {
        calculatedHours = (minutes / 60).ceil();
      }
    }

    final rawStatus = toStr(
          json['trang_thai'] ?? json['status'],
        ) ??
        'cho_xac_nhan';

    final normalizedStatus = switch (rawStatus) {
      'da_huy' || 'cancelled' => 'cancelled',
      'hoan_thanh' || 'da_hoan_thanh' || 'completed' =>
        'completed',
      'dang_cho' => 'cho_xac_nhan',
      'dang_giu_cho' => 'active',
      _ => rawStatus,
    };

    final rawHours = toInt(json['hours'] ?? json['so_gio']);

    return Booking(
      id: toInt(json['id']),
      lotName: toStr(
            json['ten_bai_xe'] ?? json['lot_name'],
          ) ??
          '',
      plate: toStr(
            json['bien_so_xe'] ?? json['plate'],
          ) ??
          '',
      hours: rawHours > 0 ? rawHours : calculatedHours,
      totalPrice: toDouble(
        json['tong_tien'] ??
            json['total_price'] ??
            json['gia_tien'],
      ),
      status: normalizedStatus,
      createdAt: DateTime.tryParse(
        toStr(json['created_at'] ?? json['ngay_tao']) ?? '',
      ),
      paymentStatus: toStr(
            json['trang_thai_thanh_toan'],
          ) ??
          'chua_thanh_toan',
      paymentCode: toStr(json['ma_thanh_toan']),
      paymentQrUrl: toStr(json['qr_url']),
      paymentExpiresAt: DateTime.tryParse(
        toStr(json['han_thanh_toan']) ?? '',
      ),
    );
  }
}
