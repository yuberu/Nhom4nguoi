import 'json_utils.dart';

class Vehicle {
  const Vehicle({
    required this.id,
    required this.plate,
    required this.type,
    required this.brand,
    this.color,
  });

  static const String car = 'car';
  static const String motorbike = 'motorbike';

  final int id;
  final String plate;
  final String type;
  final String brand;
  final String? color;

  String get typeLabel => type == car ? 'Ô tô' : 'Xe máy';

  // =========================================
  // CHUYỂN LOẠI XE TỪ BACKEND SANG FLUTTER
  // =========================================

  static String _fromApiType(dynamic value) {
    final type = (value?.toString() ?? '')
        .trim()
        .toLowerCase();

    switch (type) {
      case 'o_to':
      case 'ô tô':
      case 'car':
        return car;

      case 'xe_may':
      case 'xe máy':
      case 'motorbike':
      case 'motorcycle':
        return motorbike;

      default:
        return motorbike;
    }
  }

  // =========================================
  // CHUYỂN LOẠI XE TỪ FLUTTER SANG BACKEND
  // =========================================

  static String _toApiType(String type) {
    final value = type.trim().toLowerCase();

    if (value == car || value == 'o_to') {
      return 'o_to';
    }

    return 'xe_may';
  }

  // =========================================
  // ĐỌC DỮ LIỆU TỪ BACKEND
  // =========================================

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    return Vehicle(
      id: toInt(json['id']),
      plate: toStr(
            json['bien_so'] ??
                json['bienSo'] ??
                json['bien_so_xe'] ??
                json['plate'],
          ) ??
          '',
      type: _fromApiType(
        json['loai_xe'] ??
            json['loaiXe'] ??
            json['type'],
      ),
      brand: toStr(
            json['hang_xe'] ??
                json['ten_xe'] ??
                json['tenXe'] ??
                json['brand'],
          ) ??
          '',
      color: toStr(
        json['mau_xe'] ??
            json['mauXe'] ??
            json['color'],
      ),
    );
  }

  // =========================================
  // TẠO DỮ LIỆU GỬI BACKEND
  // =========================================

  static Map<String, dynamic> toPayload({
    required String plate,
    required String type,
    required String brand,
    String? color,
  }) {
    return {
      'bien_so': plate.trim().toUpperCase(),
      'loai_xe': _toApiType(type),
      'hang_xe': brand.trim(),
    };
  }
}