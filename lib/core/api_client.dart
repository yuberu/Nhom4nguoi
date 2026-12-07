
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'token_storage.dart';

// =========================================
// API EXCEPTION
// =========================================

class ApiException implements Exception {
  ApiException(
    this.message, {
    this.statusCode,
  });

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

// =========================================
// API CLIENT
// =========================================

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  final http.Client _http = http.Client();

  /// Callback điều hướng khi JWT hết hạn.
  Future<void> Function()? onUnauthorized;

  /// Chống xử lý nhiều request 401 đồng thời.
  Future<void>? _sessionExpiration;

  /// Đánh dấu phiên đã hết hạn.
  bool _sessionExpired = false;

  // =========================================
  // HTTP METHODS
  // =========================================

  Future<dynamic> get(String path) {
    return _send('GET', path);
  }

  Future<dynamic> post(
    String path,
    Map<String, dynamic> body,
  ) {
    return _send(
      'POST',
      path,
      body: body,
    );
  }

  Future<dynamic> put(
    String path,
    Map<String, dynamic> body,
  ) {
    return _send(
      'PUT',
      path,
      body: body,
    );
  }

  Future<dynamic> delete(String path) {
    return _send('DELETE', path);
  }

  // =========================================
  // SEND REQUEST
  // =========================================

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse(
      '${AppConfig.baseUrl}$path',
    );

    final token = await TokenStorage.read();

    final hasToken =
        token != null && token.trim().isNotEmpty;

    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (hasToken)
        'Authorization': 'Bearer ${token.trim()}',
    };

    final payload = body == null
        ? null
        : jsonEncode(body);

    final http.Response response;

    // =========================================
    // SEND HTTP REQUEST
    // =========================================

    try {
      final Future<http.Response> request;

      switch (method) {
        case 'POST':
          request = _http.post(
            uri,
            headers: headers,
            body: payload,
          );
          break;

        case 'PUT':
          request = _http.put(
            uri,
            headers: headers,
            body: payload,
          );
          break;

        case 'DELETE':
          request = _http.delete(
            uri,
            headers: headers,
          );
          break;

        default:
          request = _http.get(
            uri,
            headers: headers,
          );
      }

      response = await request.timeout(
        AppConfig.timeout,
      );
    } on TimeoutException {
      throw ApiException(
        'Máy chủ phản hồi quá lâu. Vui lòng thử lại sau.',
      );
    } on http.ClientException {
      throw ApiException(
        'Không thể kết nối máy chủ. Hãy kiểm tra kết nối mạng.',
      );
    } catch (e) {
      if (e is ApiException) rethrow;

      throw ApiException(
        'Đã xảy ra lỗi khi kết nối máy chủ.',
      );
    }

    // =========================================
    // DECODE JSON
    // =========================================

    dynamic data;

    if (response.bodyBytes.isNotEmpty) {
      try {
        final responseText = utf8.decode(
          response.bodyBytes,
        );

        data = jsonDecode(responseText);
      } on FormatException {
        data = null;
      }
    }

    // =========================================
    // HANDLE HTTP 401
    // =========================================

    if (response.statusCode == 401) {
      if (hasToken) {
        await _expireSession();
      }

      throw ApiException(
        _messageOf(data) ??
            'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        statusCode: 401,
      );
    }

    // =========================================
    // HANDLE OTHER HTTP ERRORS
    // =========================================

    if (response.statusCode >= 400) {
      throw ApiException(
        _messageOf(data) ??
            _defaultErrorMessage(response.statusCode),
        statusCode: response.statusCode,
      );
    }

    return data;
  }

  // =========================================
  // EXPIRE SESSION
  // =========================================

  Future<void> _expireSession() {
    return _sessionExpiration ??=
        _clearSessionAndNotify().whenComplete(() {
      _sessionExpiration = null;
    });
  }

  Future<void> _clearSessionAndNotify() async {
    // Chỉ xử lý một lần cho phiên hiện tại.
    if (_sessionExpired) return;

    _sessionExpired = true;

    // 1. Xóa JWT.
    await TokenStorage.clear();

    // 2. Điều hướng về Login.
    await onUnauthorized?.call();
  }

  /// Gọi sau khi đăng nhập thành công.
  /// Cho phép phiên mới hoạt động bình thường.
  void resetSession() {
    _sessionExpired = false;
    _sessionExpiration = null;
  }

  // =========================================
  // READ BACKEND MESSAGE
  // =========================================

  String? _messageOf(dynamic data) {
    if (data is Map) {
      final message = data['loi'] ??
          data['thong_bao'] ??
          data['message'] ??
          data['error'];

      if (message != null &&
          message.toString().trim().isNotEmpty) {
        return message.toString();
      }
    }

    return null;
  }

  // =========================================
  // DEFAULT ERROR MESSAGE
  // =========================================

  String _defaultErrorMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Dữ liệu gửi lên không hợp lệ.';

      case 401:
        return 'Bạn chưa đăng nhập hoặc phiên đăng nhập đã hết hạn.';

      case 403:
        return 'Bạn không có quyền thực hiện thao tác này.';

      case 404:
        return 'Không tìm thấy dữ liệu hoặc đường dẫn yêu cầu.';

      case 409:
        return 'Dữ liệu bị trùng hoặc xảy ra xung đột.';

      case 422:
        return 'Thông tin gửi lên không thể xử lý.';

      case 429:
        return 'Bạn thao tác quá nhanh. Vui lòng thử lại sau.';

      case 500:
        return 'Máy chủ đang gặp lỗi. Vui lòng thử lại sau.';

      case 502:
      case 503:
      case 504:
        return 'Máy chủ tạm thời không khả dụng.';

      default:
        return 'Đã xảy ra lỗi ($statusCode). Vui lòng thử lại.';
    }
  }
}
