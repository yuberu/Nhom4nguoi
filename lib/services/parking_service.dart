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

const String kVehiclesPath = '/xe';
const String kBookingsPath = '/dat-cho';
const String kParkingLotsPath = '/bai-xe';
const String kMonthlyTicketsPath = '/ve-thang';

class ParkingService {
  ParkingService({ApiClient? client})
      : _api = client ?? ApiClient.instance;

  final ApiClient _api;

  // =========================================
  // ĐĂNG NHẬP
  // =========================================

  Future<AuthResult> login(
    String username,
    String password,
  ) async {
    final response = await _api.post('/auth/login', {
      'ten_dang_nhap': username.trim(),
      'mat_khau': password,
    });

    final data = _unwrapMap(response);
    final rawToken = data['token'] ?? data['accessToken'];

    if (rawToken == null ||
        rawToken.toString().trim().isEmpty ||
        rawToken.toString() == 'null') {
      throw ApiException(
        'Máy chủ không trả về JWT Token hợp lệ.',
      );
    }

    final token = rawToken.toString().trim();
    final user = AppUser.fromJson(_getUserMap(data));

    _validateCustomer(user);

    await TokenStorage.save(token);
    _api.resetSession();

    return AuthResult(
      token: token,
      user: user,
    );
  }

  // =========================================
  // ĐĂNG KÝ TÀI KHOẢN
  // =========================================

  Future<void> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    String? username,
  }) async {
    await _api.post('/auth/register', {
      'ten_dang_nhap':
          (username ?? email).trim().toLowerCase(),
      'mat_khau': password,
      'ho_ten': fullName.trim(),
      'email': email.trim().toLowerCase(),
      'so_dien_thoai': phone.trim(),
    });
  }

  // =========================================
  // ĐĂNG XUẤT
  // =========================================

  Future<void> logout() async {
    await TokenStorage.clear();
    _api.resetSession();
  }

  Future<bool> hasSession() async {
    return TokenStorage.hasToken();
  }

  // =========================================
  // THÔNG TIN CÁ NHÂN
  // =========================================

  Future<AppUser> me() async {
    final response = await _api.get('/auth/me');

    final data = _unwrapMap(response);
    final user = AppUser.fromJson(_getUserMap(data));

    try {
      _validateCustomer(user);
    } catch (_) {
      await TokenStorage.clear();
      _api.resetSession();
      rethrow;
    }

    return user;
  }

  // =========================================
  // BÃI XE
  // =========================================

  Future<List<ParkingLot>> getLots() async {
    final response = await _api.get(kParkingLotsPath);

    return _asList(response)
        .map((e) => ParkingLot.fromJson(_asMap(e)))
        .toList();
  }

  // =========================================
  // DANH SÁCH CHỖ ĐỖ
  // =========================================

  Future<List<Map<String, dynamic>>> getParkingSlots(
    int lotId, {
    String? vehicleType,
    String? status,
  }) async {
    if (lotId <= 0) {
      throw ApiException('Bãi xe không hợp lệ.');
    }

    final query = <String, String>{};

    if (vehicleType != null) {
      query['loai_xe'] =
          _normalizeVehicleType(vehicleType);
    }

    if (status != null) {
      query['trang_thai'] = status;
    }

    final suffix = query.isEmpty
        ? ''
        : '?${Uri(queryParameters: query).query}';

    final response = await _api.get(
      '$kParkingLotsPath/$lotId/cho-do$suffix',
    );

    return _asList(response)
        .map(_asMap)
        .toList();
  }

  // =========================================
  // PHƯƠNG TIỆN
  // =========================================

  Future<List<Vehicle>> getVehicles() async {
    final response = await _api.get(kVehiclesPath);

    return _asList(response)
        .map((e) => Vehicle.fromJson(_asMap(e)))
        .toList();
  }

  Future<Vehicle> createVehicle({
    required String plate,
    required String type,
    required String brand,
    String? color,
  }) async {
    final response = await _api.post(
      kVehiclesPath,
      _vehiclePayload(
        plate: plate,
        type: type,
        brand: brand,
      ),
    );

    return Vehicle.fromJson(
      _unwrapMap(response),
    );
  }

  Future<Vehicle> updateVehicle(
    int id, {
    required String plate,
    required String type,
    required String brand,
    String? color,
  }) async {
    final response = await _api.put(
      '$kVehiclesPath/$id',
      _vehiclePayload(
        plate: plate,
        type: type,
        brand: brand,
      ),
    );

    return Vehicle.fromJson(
      _unwrapMap(response),
    );
  }

  Future<void> deleteVehicle(int id) async {
    if (id <= 0) {
      throw ApiException(
        'Phương tiện không hợp lệ.',
      );
    }

    await _api.delete('$kVehiclesPath/$id');
  }

  Map<String, dynamic> _vehiclePayload({
    required String plate,
    required String type,
    required String brand,
  }) {
    return {
      'bien_so': plate.trim(),
      'loai_xe': _normalizeVehicleType(type),
      'hang_xe': brand.trim(),
    };
  }

  // =========================================
  // ĐẶT CHỖ
  // =========================================

  Future<List<Booking>> getBookings() async {
    final response = await _api.get(kBookingsPath);

    return _asList(response)
        .map((e) => Booking.fromJson(_asMap(e)))
        .toList();
  }

  Future<Booking> getBookingDetail(
    int bookingId,
  ) async {
    _validateBookingId(bookingId);

    final bookings = await getBookings();

    for (final booking in bookings) {
      if (booking.id == bookingId) {
        return booking;
      }
    }

    throw ApiException(
      'Không tìm thấy đơn đặt chỗ.',
    );
  }

  Future<Booking> createBooking({
    required int lotId,
    required int vehicleId,
    required int hours,
    int? slotId,
    DateTime? startTime,
  }) async {
    if (lotId <= 0) {
      throw ApiException('Bãi xe không hợp lệ.');
    }

    if (vehicleId <= 0) {
      throw ApiException(
        'Vui lòng chọn phương tiện.',
      );
    }

    if (hours < 1 || hours > 24) {
      throw ApiException(
        'Số giờ đặt chỗ phải từ 1 đến 24.',
      );
    }

    final selectedSlotId = slotId ??
        await _findAvailableSlot(
          lotId: lotId,
          vehicleId: vehicleId,
        );

    final start =
        (startTime ?? DateTime.now()).toUtc();

    final end = start.add(
      Duration(hours: hours),
    );

    final response = await _api.post(
      kBookingsPath,
      {
        'xe_id': vehicleId,
        'cho_do_id': selectedSlotId,
        'bat_dau': start.toIso8601String(),
        'het_han': end.toIso8601String(),
      },
    );

    return Booking.fromJson(
      _unwrapMap(response),
    );
  }

  Future<int> _findAvailableSlot({
    required int lotId,
    required int vehicleId,
  }) async {
    final response = await _api.get(kVehiclesPath);

    final vehicles = _asList(response)
        .map(_asMap);

    Map<String, dynamic>? selectedVehicle;

    for (final vehicle in vehicles) {
      if (vehicle['id'].toString() ==
          vehicleId.toString()) {
        selectedVehicle = vehicle;
        break;
      }
    }

    if (selectedVehicle == null) {
      throw ApiException(
        'Không tìm thấy phương tiện.',
      );
    }

    final vehicleType = _normalizeVehicleType(
      selectedVehicle['loai_xe']?.toString() ?? '',
    );

    final slots = await getParkingSlots(
      lotId,
      vehicleType: vehicleType,
      status: 'trong',
    );

    if (slots.isEmpty) {
      throw ApiException(
        'Bãi xe hiện không còn chỗ trống phù hợp.',
      );
    }

    final slotId = int.tryParse(
      slots.first['id'].toString(),
    );

    if (slotId == null || slotId <= 0) {
      throw ApiException(
        'Mã chỗ đỗ không hợp lệ.',
      );
    }

    return slotId;
  }

  Future<void> cancelBooking(
    int bookingId,
  ) async {
    _validateBookingId(bookingId);

    await _api.patch(
      '$kBookingsPath/$bookingId/huy',
      {},
    );
  }

  // =========================================
  // VÉ THÁNG
  // =========================================

  /// Lấy danh sách vé tháng của khách hàng.
  Future<List<Map<String, dynamic>>>
      getMonthlyTickets() async {
    final response = await _api.get(
      kMonthlyTicketsPath,
    );

    return _asList(response)
        .map(_asMap)
        .toList();
  }

  /// Đăng ký vé tháng mới.
  Future<Map<String, dynamic>>
      createMonthlyTicket({
    required int vehicleId,
    required int lotId,
    required int months,
    String paymentMethod = 'tien_mat',
  }) async {
    if (vehicleId <= 0) {
      throw ApiException(
        'Vui lòng chọn phương tiện.',
      );
    }

    if (lotId <= 0) {
      throw ApiException(
        'Bãi xe không hợp lệ.',
      );
    }

    if (months < 1 || months > 12) {
      throw ApiException(
        'Số tháng đăng ký phải từ 1 đến 12.',
      );
    }

    final response = await _api.post(
      kMonthlyTicketsPath,
      {
        'xe_id': vehicleId,
        'bai_xe_id': lotId,
        'so_thang': months,
        'phuong_thuc': paymentMethod,
      },
    );

    return _unwrapMap(response);
  }

  /// Gia hạn vé tháng đã đăng ký.
  Future<Map<String, dynamic>>
      renewMonthlyTicket({
    required int ticketId,
    required int months,
    String paymentMethod = 'tien_mat',
  }) async {
    if (ticketId <= 0) {
      throw ApiException(
        'Mã vé tháng không hợp lệ.',
      );
    }

    if (months < 1 || months > 12) {
      throw ApiException(
        'Số tháng gia hạn phải từ 1 đến 12.',
      );
    }

    final response = await _api.patch(
      '$kMonthlyTicketsPath/$ticketId/gia-han',
      {
        'so_thang': months,
        'phuong_thuc': paymentMethod,
      },
    );

    return _unwrapMap(response);
  }

  // =========================================
  // THANH TOÁN
  // =========================================

  Future<Map<String, dynamic>> createPayment(
    int bookingId,
  ) async {
    throw ApiException(
      'Backend mới chưa xác nhận hỗ trợ thanh toán QR.',
    );
  }

  Future<Map<String, dynamic>> getPaymentStatus(
    int bookingId,
  ) async {
    throw ApiException(
      'Backend mới chưa xác nhận API trạng thái thanh toán.',
    );
  }

  Future<Booking> confirmPayment(
    int bookingId,
  ) async {
    throw ApiException(
      'Backend mới chưa xác nhận API thanh toán.',
    );
  }

  // =========================================
  // HÀM HỖ TRỢ
  // =========================================

  void _validateCustomer(AppUser user) {
    final role = user.role
        ?.trim()
        .toLowerCase();

    if (role != 'khach_hang') {
      throw ApiException(
        'Ứng dụng hiện chỉ hỗ trợ tài khoản khách hàng.',
      );
    }
  }

  void _validateBookingId(int bookingId) {
    if (bookingId <= 0) {
      throw ApiException(
        'Mã đặt chỗ không hợp lệ.',
      );
    }
  }

  String _normalizeVehicleType(
    String type,
  ) {
    final value = type.trim().toLowerCase();

    if ([
      'xe_may',
      'xe máy',
      'xemay',
      'motorbike',
      'motorcycle',
      'bike',
    ].contains(value)) {
      return 'xe_may';
    }

    if ([
      'o_to',
      'ô tô',
      'oto',
      'car',
    ].contains(value)) {
      return 'o_to';
    }

    throw ApiException(
      'Loại phương tiện không hợp lệ.',
    );
  }

  Map<String, dynamic> _getUserMap(
    Map<String, dynamic> data,
  ) {
    final user = data['nguoi_dung'] ??
        data['nguoiDung'] ??
        data['user'];

    if (user != null) {
      return _asMap(user);
    }

    if (data.containsKey('id')) {
      return data;
    }

    throw ApiException(
      'Máy chủ không trả về thông tin người dùng.',
    );
  }

  Map<String, dynamic> _asMap(
    dynamic data,
  ) {
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    throw ApiException(
      'Dữ liệu máy chủ trả về không hợp lệ.',
    );
  }

  Map<String, dynamic> _unwrapMap(
    dynamic data,
  ) {
    final map = _asMap(data);

    for (final key in [
      'du_lieu',
      'duLieu',
      'data',
    ]) {
      if (map[key] is Map) {
        return _asMap(map[key]);
      }
    }

    return map;
  }

  List<dynamic> _asList(
    dynamic data,
  ) {
    if (data is List) {
      return data;
    }

    if (data is Map) {
      for (final key in [
        'du_lieu',
        'duLieu',
        'data',
      ]) {
        if (data[key] is List) {
          return data[key] as List;
        }
      }
    }

    throw ApiException(
      'Dữ liệu danh sách máy chủ trả về không hợp lệ.',
    );
  }
}