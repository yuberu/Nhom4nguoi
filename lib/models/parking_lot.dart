import 'json_utils.dart';

class ParkingLot {
  const ParkingLot({
    required this.id,
    required this.name,
    required this.address,
    this.description = '',
    this.imageUrl = '',
    this.capacity = 0,
    this.availableSpaces = 0,
    this.hourlyPrice = 0,
    this.monthlyPrice = 0,
    this.status = '',
    this.latitude = 0,
    this.longitude = 0,
    this.createdAt,
  });

  final int id;
  final String name;
  final String address;
  final String description;
  final String imageUrl;
  final int capacity;
  final int availableSpaces;
  final double hourlyPrice;
  final double monthlyPrice;
  final String status;
  final double latitude;
  final double longitude;
  final DateTime? createdAt;

  factory ParkingLot.fromJson(
    Map<String, dynamic> json,
  ) {
    return ParkingLot(
      id: toInt(json['id']),
      name: toStr(
        json['ten'] ?? json['ten_bai'],
      ) ?? '',
      address: toStr(json['dia_chi']) ?? '',
      description: toStr(json['mo_ta']) ?? '',
      imageUrl: toStr(
        json['anh_url'] ?? json['hinh_anh'],
      ) ?? '',
      capacity: toInt(
        json['tong_cho'] ?? json['suc_chua'],
      ),
      availableSpaces: toInt(json['cho_trong']),
      hourlyPrice: toDouble(json['gia_gio']),
      monthlyPrice: toDouble(json['gia_thang']),
      status: toStr(json['trang_thai']) ?? '',

      // Tọa độ đúng với database Supabase.
      latitude: toDouble(
        json['latitude'] ?? json['vi_do'],
      ),
      longitude: toDouble(
        json['longitude'] ?? json['kinh_do'],
      ),

      createdAt: json['ngay_tao'] == null
          ? null
          : DateTime.tryParse(
              json['ngay_tao'].toString(),
            ),
    );
  }
}