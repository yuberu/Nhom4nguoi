import '../core/api_client.dart';
import '../core/token_storage.dart';

import '../models/app_user.dart';
import '../models/booking.dart';
import '../models/parking_lot.dart';
import '../models/vehicle.dart';

class AuthResult {
  const AuthResult({required this.token, required this.user});

  final String token;
  final AppUser user;
}

// =========================================
// ĐƯỜNG DẪN API KHÁCH HÀNG
// =========================================

const String kVehiclesPath = '/xe';
const String kBookingsPath = '/dat-cho';
const String kParkingLotsPath = '/bai-xe';

class ParkingService {
  ParkingService({ApiClient? client}) : _api = client ?? ApiClient.instance;

  final ApiClient _api;

  // =========================================
  // XÁC THỰC
  // =========================================

  Future<AuthResult> login(String email, String password) async {
    final data = _unwrapMap(
      await _api.post('/auth/login', {
        'email': email.trim().toLowerCase(),
        'matKhau': password,
      }),
    );

    final token = data['token']?.toString();

    if (token == null || token.trim().isEmpty || token == 'null') {
      throw ApiException('Máy chủ không trả về JWT Token hợp lệ.');
    }

    final user = AppUser.fromJson(_getUserMap(data));

    final role = user.role?.trim().toUpperCase();

    if (role != 'KHACH') {
      await TokenStorage.clear();

      throw ApiException('Ứng dụng hiện chỉ hỗ trợ tài khoản khách hàng.');
    }

    await TokenStorage.save(token.trim());
    _api.resetSession();

    return AuthResult(token: token.trim(), user: user);
  }

  Future<void> logout() async {
    await TokenStorage.clear();
    _api.resetSession();
  }

  Future<bool> hasSession() async {
    return TokenStorage.hasToken();
  }

  // =========================================
  // ĐĂNG KÝ
  // =========================================

  Future<AppUser> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final data = _unwrapMap(
      await _api.post('/auth/register', {
        'hoTen': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'soDienThoai': phone.trim(),
        'matKhau': password,
      }),
    );

    final user = AppUser.fromJson(_getUserMap(data));

    final role = user.role?.trim().toUpperCase();

    if (role != 'KHACH') {
      throw ApiException('Máy chủ không tạo được tài khoản khách hàng hợp lệ.');
    }

    return user;
  }

  // =========================================
  // THÔNG TIN CÁ NHÂN
  // =========================================

  Future<AppUser> me() async {
    final data = _unwrapMap(await _api.get('/auth/me'));

    final user = AppUser.fromJson(_getUserMap(data));

    final role = user.role?.trim().toUpperCase();

    if (role != 'KHACH') {
      await TokenStorage.clear();

      throw ApiException('Tài khoản không được phép sử dụng ứng dụng.');
    }

    return user;
  }

  // =========================================
  // BÃI XE
  // =========================================

  Future<List<ParkingLot>> getLots() async {
    final response = await _api.get(kParkingLotsPath);

    return _asList(
      response,
    ).map((e) => ParkingLot.fromJson(_asMap(e))).toList();
  }

  // =========================================
  // PHƯƠNG TIỆN
  // =========================================

  Future<List<Vehicle>> getVehicles() async {
    final response = await _api.get(kVehiclesPath);

    return _asList(response).map((e) => Vehicle.fromJson(_asMap(e))).toList();
  }

  Future<Vehicle> createVehicle({
    required String plate,
    required String type,
    required String brand,
    String? color,
  }) async {
    final data = await _api.post(
      kVehiclesPath,
      Vehicle.toPayload(plate: plate, type: type, brand: brand, color: color),
    );

    return Vehicle.fromJson(_unwrapMap(data));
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
      Vehicle.toPayload(plate: plate, type: type, brand: brand, color: color),
    );

    return Vehicle.fromJson(_unwrapMap(data));
  }

  Future<void> deleteVehicle(int id) async {
    await _api.delete('$kVehiclesPath/$id');
  }

  // =========================================
  // ĐẶT CHỖ
  // =========================================

  Future<List<Booking>> getBookings() async {
    final response = await _api.get(kBookingsPath);

    return _asList(response).map((e) => Booking.fromJson(_asMap(e))).toList();
  }

  Future<Booking> getBookingDetail(int bookingId) async {
    _validateBookingId(bookingId);

    final data = await _api.get('$kBookingsPath/$bookingId');

    return Booking.fromJson(_unwrapMap(data));
  }

  Future<Booking> createBooking({
    required int lotId,
    required int vehicleId,
    required int hours,
  }) async {
    if (lotId <= 0) {
      throw ApiException('Bãi xe không hợp lệ.');
    }

    if (vehicleId <= 0) {
      throw ApiException('Vui lòng chọn phương tiện.');
    }

    if (hours < 1 || hours > 24) {
      throw ApiException('Số giờ đặt chỗ phải từ 1 đến 24.');
    }

    final data = await _api.post(kBookingsPath, {
      'baiXeId': lotId,
      'xeId': vehicleId,
      'soGio': hours,
    });

    return Booking.fromJson(_unwrapMap(data));
  }

  Future<void> cancelBooking(int bookingId) async {
    _validateBookingId(bookingId);

    await _api.patch('$kBookingsPath/$bookingId/huy', {});
  }

  // =========================================
  // THANH TOÁN QR MÔ PHỎNG
  // =========================================

  Future<Map<String, dynamic>> createPayment(int bookingId) async {
    _validateBookingId(bookingId);

    final data = await _api.post('$kBookingsPath/$bookingId/tao-qr', {});

    final payment = _unwrapMap(data);

    final qrImage = payment['anh_qr']?.toString();

    if (qrImage == null || qrImage.isEmpty) {
      throw ApiException('Máy chủ không trả về ảnh QR thanh toán.');
    }

    return payment;
  }

  Future<Map<String, dynamic>> getPaymentStatus(int bookingId) async {
    _validateBookingId(bookingId);

    final data = await _api.get('$kBookingsPath/$bookingId/trang-thai');

    return _unwrapMap(data);
  }

  Future<Booking> confirmPayment(int bookingId) async {
    _validateBookingId(bookingId);

    final data = await _api.patch('$kBookingsPath/$bookingId/thanh-toan', {});

    return Booking.fromJson(_unwrapMap(data));
  }

  // =========================================
  // HÀM HỖ TRỢ
  // =========================================

  void _validateBookingId(int bookingId) {
    if (bookingId <= 0) {
      throw ApiException('Mã đặt chỗ không hợp lệ.');
    }
  }

  Map<String, dynamic> _getUserMap(Map<String, dynamic> data) {
    final user = data['user'] ?? data['nguoiDung'];

    if (user == null) {
      throw ApiException('Máy chủ không trả về thông tin người dùng.');
    }

    return _asMap(user);
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw ApiException('Dữ liệu máy chủ trả về không hợp lệ.');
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

    if (data is Map) {
      if (data['du_lieu'] is List) {
        return data['du_lieu'] as List;
      }

      if (data['duLieu'] is List) {
        return data['duLieu'] as List;
      }

      if (data['data'] is List) {
        return data['data'] as List;
      }
    }

    throw ApiException('Dữ liệu danh sách máy chủ trả về không hợp lệ.');
  }
}
