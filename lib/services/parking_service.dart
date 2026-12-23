
import '../core/api_client.dart';
import '../core/token_storage.dart';

import '../models/app_user.dart';
import '../models/booking.dart';
import '../models/parking_lot.dart';
import '../models/vehicle.dart';

class AuthResult {
  const AuthResult({
    required this.token,
    required this.user,
  });

  final String token;
  final AppUser user;
}

// =========================================
// ĐƯỜNG DẪN API KHÁCH HÀNG
// =========================================

const String kVehiclesPath = '/xe';
const String kBookingsPath = '/dat-cho';
const String kParkingLotsPath = '/bai-xe';

// =========================================
// PARKING SERVICE
// =========================================

class ParkingService {
  ParkingService({ApiClient? client})
      : _api = client ?? ApiClient.instance;

  final ApiClient _api;

  // =========================================
  // XÁC THỰC
  // =========================================

  /// Đăng nhập tài khoản khách hàng.
  Future<AuthResult> login(
    String email,
    String password,
  ) async {
    final data = _asMap(
      await _api.post('/auth/dang-nhap', {
        'email': email.trim(),
        'matKhau': password,
      }),
    );

    final token = data['token']?.toString();

    if (token == null ||
        token.trim().isEmpty ||
        token == 'null') {
      throw ApiException(
        'Máy chủ không trả về JWT Token hợp lệ.',
      );
    }

    final user = AppUser.fromJson(
      _asMap(data['nguoiDung']),
    );

    final role = user.role?.trim().toUpperCase();

    // Chỉ cho phép khách hàng.
    if (role != 'KHACH') {
      await TokenStorage.clear();

      throw ApiException(
        'Ứng dụng hiện chỉ hỗ trợ tài khoản khách hàng.',
      );
    }

    // Lưu JWT.
    await TokenStorage.save(token.trim());

    // Bắt đầu phiên mới.
    _api.resetSession();

    return AuthResult(
      token: token.trim(),
      user: user,
    );
  }

  /// Đăng xuất.
  Future<void> logout() async {
    await TokenStorage.clear();
  }

  /// Kiểm tra có JWT hay không.
  Future<bool> hasSession() async {
    return TokenStorage.hasToken();
  }

  /// Đăng ký tài khoản khách hàng.
  Future<AppUser> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final data = _asMap(
      await _api.post('/auth/dang-ky', {
        'hoTen': fullName.trim(),
        'email': email.trim(),
        'soDienThoai': phone.trim(),
        'matKhau': password,
      }),
    );

    final user = AppUser.fromJson(
      _asMap(data['nguoiDung']),
    );

    final role = user.role?.trim().toUpperCase();

    if (role != 'KHACH') {
      throw ApiException(
        'Máy chủ không tạo được tài khoản khách hàng hợp lệ.',
      );
    }

    return user;
  }

  /// Kiểm tra thông tin người dùng hiện tại.
  Future<AppUser> me() async {
    final data = _asMap(
      await _api.get('/auth/me'),
    );

    if (data['nguoiDung'] == null) {
      throw ApiException(
        'Máy chủ không trả về thông tin người dùng.',
      );
    }

    final user = AppUser.fromJson(
      _asMap(data['nguoiDung']),
    );

    final role = user.role?.trim().toUpperCase();

    if (role != 'KHACH') {
      await TokenStorage.clear();

      throw ApiException(
        'Tài khoản không được phép sử dụng ứng dụng.',
      );
    }

    return user;
  }

  // =========================================
  // BÃI XE
  // =========================================

  Future<List<ParkingLot>> getLots() async {
    final response = await _api.get(
      kParkingLotsPath,
    );

    return _asList(response)
        .map(
          (e) => ParkingLot.fromJson(
            _asMap(e),
          ),
        )
        .toList();
  }

  // =========================================
  // PHƯƠNG TIỆN
  // =========================================

  Future<List<Vehicle>> getVehicles() async {
    final response = await _api.get(
      kVehiclesPath,
    );

    return _asList(response)
        .map(
          (e) => Vehicle.fromJson(
            _asMap(e),
          ),
        )
        .toList();
  }

  Future<Vehicle> createVehicle({
    required String plate,
    required String type,
    required String brand,
    String? color,
  }) async {
    final data = await _api.post(
      kVehiclesPath,
      Vehicle.toPayload(
        plate: plate,
        type: type,
        brand: brand,
        color: color,
      ),
    );

    return Vehicle.fromJson(
      _unwrapMap(data),
    );
  }

  Future<Vehicle> updateVehicle(
    int id, {
    required String plate,
    required String type,
    required String brand,
    String? color,
  }) async {
    final data = await _api.put(
      '$kVehiclesPath/$id',
      Vehicle.toPayload(
        plate: plate,
        type: type,
        brand: brand,
        color: color,
      ),
    );

    return Vehicle.fromJson(
      _unwrapMap(data),
    );
  }

  Future<void> deleteVehicle(int id) async {
    await _api.delete(
      '$kVehiclesPath/$id',
    );
  }

  // =========================================
  // ĐẶT CHỖ
  // =========================================

  Future<List<Booking>> getBookings() async {
    final response = await _api.get(
      kBookingsPath,
    );

    return _asList(response)
        .map(
          (e) => Booking.fromJson(
            _asMap(e),
          ),
        )
        .toList();
  }

  /// Tạo đặt chỗ.
  /// Backend yêu cầu:
  /// - bai_xe_id
  /// - xe_id
  /// - thoi_gian_bat_dau
  /// - thoi_gian_ket_thuc

Future<Booking> createBooking({
  required int lotId,
  required int vehicleId,
  required int hours,
}) async {
  if (hours < 1 || hours > 72) {
    throw ApiException(
      'Số giờ đặt chỗ phải từ 1 đến 72.',
    );
  }

  final data = await _api.post(
    kBookingsPath,
    {
      'baiXeId': lotId,
      'xeId': vehicleId,
      'soGio': hours,
    },
  );

  return Booking.fromJson(
    _unwrapMap(data),
  );
}

  /// Hủy đặt chỗ.
  Future<void> cancelBooking(int id) async {
    await _api.put(
      '$kBookingsPath/$id/huy',
      {},
    );
  }

  // =========================================
  // HÀM HỖ TRỢ XỬ LÝ JSON
  // =========================================

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw ApiException(
      'Dữ liệu máy chủ trả về không hợp lệ.',
    );
  }

  Map<String, dynamic> _unwrapMap(dynamic data) {
    final map = _asMap(data);

    if (map['du_lieu'] is Map) {
      return _asMap(map['du_lieu']);
    }

    if (map['duLieu'] is Map) {
      return _asMap(map['duLieu']);
    }

    if (map['data'] is Map) {
      return _asMap(map['data']);
    }

    return map;
  }

  List<dynamic> _asList(dynamic data) {
    if (data is List) {
      return data;
    }

    if (data is Map && data['du_lieu'] is List) {
      return data['du_lieu'] as List;
    }

    if (data is Map && data['duLieu'] is List) {
      return data['duLieu'] as List;
    }

    if (data is Map && data['data'] is List) {
      return data['data'] as List;
    }

    throw ApiException(
      'Dữ liệu danh sách máy chủ trả về không hợp lệ.',
    );
  }
  Future<Map<String, dynamic>> createPayment(int bookingId) async {
  final data = await _api.post(
    '$kBookingsPath/$bookingId/thanh-toan',
    {},
  );

  return _unwrapMap(data);
}

Future<Map<String, dynamic>> getPaymentStatus(int bookingId) async {
  final data = await _api.get(
    '$kBookingsPath/$bookingId/thanh-toan',
  );

  return _unwrapMap(data);
}
}
