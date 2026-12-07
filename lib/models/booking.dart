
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
  });

  final int id;
  final String lotName;
  final String plate;
  final int hours;
  final double totalPrice;
  final String status;
  final DateTime? createdAt;

  /// Trạng thái hiển thị cho khách hàng.
  String get statusLabel => switch (status) {
        'active' => 'Đang giữ chỗ',
        'cho_xac_nhan' => 'Chờ xác nhận',
        'dang_cho' => 'Chờ xác nhận',
        'dang_giu_cho' => 'Đang giữ chỗ',
        'hoan_thanh' => 'Hoàn thành',
        'da_hoan_thanh' => 'Hoàn thành',
        'completed' => 'Hoàn thành',
        'da_huy' => 'Đã hủy',
        'cancelled' => 'Đã hủy',
        _ => status,
      };

  /// Chuyển JSON Backend thành Booking.
  factory Booking.fromJson(Map<String, dynamic> json) {
    final startAt = DateTime.tryParse(
      toStr(json['thoi_gian_bat_dau']) ?? '',
    );

    final endAt = DateTime.tryParse(
      toStr(json['thoi_gian_ket_thuc']) ?? '',
    );

    int calculatedHours = 0;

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
      'da_huy' => 'cancelled',
      'hoan_thanh' || 'da_hoan_thanh' => 'completed',
      'dang_cho' => 'cho_xac_nhan',
      'dang_giu_cho' => 'active',
      _ => rawStatus,
    };

    final rawHours = toInt(json['hours']);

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
        json['total_price'] ??
            json['tong_tien'] ??
            json['gia_tien'],
      ),
      status: normalizedStatus,
      createdAt: DateTime.tryParse(
        toStr(json['created_at']) ?? '',
      ),
    );
  }
}
