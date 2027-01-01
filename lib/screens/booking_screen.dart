import 'dart:math';

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/booking.dart';
import '../models/parking_lot.dart';
import '../models/vehicle.dart';
import '../services/parking_service.dart';
import '../widgets/snack.dart';
import 'payment_screen.dart';
import 'vehicle_form_screen.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({
    super.key,
    required this.lot,
  });

  final ParkingLot lot;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _formKey = GlobalKey<FormState>();

  final _hoursCtrl = TextEditingController(text: '1');

  final _service = ParkingService();

  List<Vehicle> _vehicles = [];

  // Danh sách ID các phương tiện được chọn.
  final Set<int> _selectedVehicleIds = {};

  // Bảng giá riêng của từng phương tiện.
  final Map<int, num> _hourlyPrices = {};
  final Map<int, num> _dailyMaxPrices = {};

  bool _loading = true;
  bool _submitting = false;
  bool _loadingPrice = false;

  String? _error;
  String? _priceError;

  int _priceRequest = 0;

  // =========================================
  // TÍNH THỜI GIAN VÀ TỔNG TIỀN
  // =========================================

  int get _hours =>
      int.tryParse(_hoursCtrl.text.trim()) ?? 0;

  List<Vehicle> get _selectedVehicles {
    return _vehicles
        .where(
          (vehicle) =>
              _selectedVehicleIds.contains(vehicle.id),
        )
        .toList();
  }

  num? get _totalPrice {
    if (_selectedVehicleIds.isEmpty ||
        _hours < 1 ||
        _hours > 24) {
      return null;
    }

    num total = 0;

    for (final vehicleId in _selectedVehicleIds) {
      final hourlyPrice = _hourlyPrices[vehicleId];
      final dailyMaxPrice =
          _dailyMaxPrices[vehicleId];

      if (hourlyPrice == null ||
          dailyMaxPrice == null) {
        return null;
      }

      total += min(
        hourlyPrice * _hours,
        dailyMaxPrice,
      );
    }

    return total;
  }

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  @override
  void dispose() {
    _hoursCtrl.dispose();
    super.dispose();
  }

  // =========================================
  // TẢI DANH SÁCH PHƯƠNG TIỆN
  // =========================================

  Future<void> _loadVehicles() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final vehicles = await _service.getVehicles();

      if (!mounted) return;

      setState(() {
        _vehicles = vehicles;

        final validIds =
            vehicles.map((v) => v.id).toSet();

        _selectedVehicleIds.removeWhere(
          (id) => !validIds.contains(id),
        );

        // Mặc định chọn xe đầu tiên.
        if (_selectedVehicleIds.isEmpty &&
            vehicles.isNotEmpty) {
          _selectedVehicleIds.add(
            vehicles.first.id,
          );
        }

        _loading = false;
      });

      await _loadPrices();
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error =
            'Không thể tải danh sách xe. '
            'Vui lòng thử lại.';
        _loading = false;
      });
    }
  }

  // =========================================
  // LẤY GIÁ TẤT CẢ PHƯƠNG TIỆN ĐÃ CHỌN
  // =========================================

  Future<void> _loadPrices() async {
    final request = ++_priceRequest;

    final vehicleIds =
        _selectedVehicleIds.toList();

    setState(() {
      _hourlyPrices.clear();
      _dailyMaxPrices.clear();
      _priceError = null;
      _loadingPrice = vehicleIds.isNotEmpty;
    });

    if (vehicleIds.isEmpty) return;

    try {
      final results = await Future.wait(
        vehicleIds.map(
          (vehicleId) =>
              _service.getBookingPrice(
            lotId: widget.lot.id,
            vehicleId: vehicleId,
          ),
        ),
      );

      if (!mounted ||
          request != _priceRequest) {
        return;
      }

      setState(() {
        for (var i = 0;
            i < vehicleIds.length;
            i++) {
          final vehicleId = vehicleIds[i];
          final price = results[i];

          _hourlyPrices[vehicleId] =
              price['gia_theo_gio']!;

          _dailyMaxPrices[vehicleId] =
              price['gia_toi_da_ngay']!;
        }

        _loadingPrice = false;
      });
    } on ApiException catch (e) {
      if (!mounted ||
          request != _priceRequest) {
        return;
      }

      setState(() {
        _priceError = e.message;
        _loadingPrice = false;
      });
    } catch (_) {
      if (!mounted ||
          request != _priceRequest) {
        return;
      }

      setState(() {
        _priceError =
            'Không thể tải bảng giá '
            'của các phương tiện.';
        _loadingPrice = false;
      });
    }
  }

  // =========================================
  // CHỌN HOẶC BỎ CHỌN PHƯƠNG TIỆN
  // =========================================

  Future<void> _toggleVehicle(
    int vehicleId,
    bool selected,
  ) async {
    if (_submitting) return;

    setState(() {
      if (selected) {
        _selectedVehicleIds.add(vehicleId);
      } else {
        _selectedVehicleIds.remove(vehicleId);
      }
    });

    await _loadPrices();
  }

  // =========================================
  // THÊM PHƯƠNG TIỆN MỚI
  // =========================================

  Future<void> _addVehicle() async {
    if (_submitting) return;

    final vehicle =
        await Navigator.push<Vehicle>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const VehicleFormScreen(),
      ),
    );

    if (!mounted || vehicle == null) {
      return;
    }

    setState(() {
      _vehicles.removeWhere(
        (v) => v.id == vehicle.id,
      );

      _vehicles.insert(0, vehicle);

      // Thêm xe mới vào danh sách được chọn.
      _selectedVehicleIds.add(vehicle.id);
    });

    await _loadPrices();

    if (!mounted) return;

    showSnack(
      context,
      'Đã thêm phương tiện thành công.',
    );
  }

  // =========================================
  // XÁC NHẬN ĐẶT CHỖ
  // =========================================

  
  // =========================================
  // XÁC NHẬN ĐẶT CHỖ
  // =========================================

  Future<void> _submit() async {
    if (_submitting || _loading) {
      return;
    }

    if (_selectedVehicleIds.isEmpty) {
      showSnack(
        context,
        'Vui lòng chọn ít nhất một phương tiện.',
      );
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (_loadingPrice) {
      showSnack(
        context,
        'Vui lòng chờ tải bảng giá.',
      );
      return;
    }

    if (_totalPrice == null) {
      showSnack(
        context,
        'Chưa lấy được bảng giá gửi xe.',
      );
      return;
    }

    setState(() {
      _submitting = true;
    });

    try {
      final vehicleIds = _selectedVehicleIds.toList();

      List<Booking> bookings;

      if (vehicleIds.length == 1) {
        final booking = await _service.createBooking(
          lotId: widget.lot.id,
          vehicleId: vehicleIds.first,
          hours: _hours,
        );

        bookings = [booking];
      } else {
        bookings = await _service.createMultipleBookings(
          lotId: widget.lot.id,
          vehicleIds: vehicleIds,
          hours: _hours,
        );
      }

      if (!mounted) return;

      if (bookings.length != vehicleIds.length) {
        throw ApiException(
          'Số đơn đặt chỗ máy chủ trả về không khớp.',
        );
      }

      final result = await Navigator.push<Booking>(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentScreen(
            bookings: bookings,
          ),
        ),
      );

      if (!mounted) return;

      Navigator.pop<Booking>(
        context,
        result ?? bookings.first,
      );
    } on ApiException catch (e) {
      if (mounted) {
        showSnack(context, e.message);
      }
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'Không thể đặt chỗ. Vui lòng thử lại.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }


  // =========================================
  // ĐỊNH DẠNG TIỀN
  // =========================================

  String _formatPrice(num value) {
    final digits = value.round().toString();

    return digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
  }

  // =========================================
  // GIAO DIỆN CHÍNH
  // =========================================

  @override
  Widget build(BuildContext context) {
    final ready =
        !_loading && _error == null;

    final count = _selectedVehicleIds.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Đặt chỗ gửi xe'),
        centerTitle: true,
      ),

      body: _buildBody(context),

      bottomNavigationBar: ready
          ? SafeArea(
              minimum:
                  const EdgeInsets.fromLTRB(
                20,
                8,
                20,
                16,
              ),
              child: SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: _submitting ||
                          _selectedVehicleIds
                              .isEmpty ||
                          _loadingPrice ||
                          _totalPrice == null
                      ? null
                      : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child:
                              CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(
                          Icons.check_circle_outline,
                        ),
                  label: Text(
                    _submitting
                        ? 'Đang xử lý...'
                        : count > 1
                            ? 'Xác nhận đặt '
                                '$count chỗ'
                            : 'Xác nhận đặt chỗ',
                  ),
                ),
              ),
            )
          : null,
    );
  }

  // =========================================
  // NỘI DUNG MÀN HÌNH
  // =========================================

  Widget _buildBody(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                size: 48,
                color: cs.error,
              ),

              const SizedBox(height: 12),

              Text(
                _error!,
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 16),

              FilledButton.tonalIcon(
                onPressed: _loadVehicles,
                icon: const Icon(Icons.refresh),
                label: const Text('Thử tải lại'),
              ),
            ],
          ),
        ),
      );
    }

    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
    );

    final selectedCount =
        _selectedVehicleIds.length;

    final totalPrice = _totalPrice;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        20,
        12,
        20,
        24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            // =================================
            // THÔNG TIN BÃI XE
            // =================================

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius:
                    BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.lot.name,
                    style: theme.textTheme
                        .titleLarge
                        ?.copyWith(
                      color: cs.onPrimary,
                      fontWeight:
                          FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    widget.lot.address,
                    style: TextStyle(
                      color: cs.onPrimary,
                    ),
                  ),

                  const SizedBox(height: 8),

                  if (_loadingPrice)
                    Text(
                      'Đang tải bảng giá...',
                      style: TextStyle(
                        color: cs.onPrimary,
                      ),
                    )
                  else if (_selectedVehicles
                      .isNotEmpty)
                    Text(
                      _selectedVehicles
                          .map((vehicle) {
                        final price =
                            _hourlyPrices[
                                vehicle.id];

                        if (price == null) {
                          return '${vehicle.typeLabel}: '
                              'Chưa có giá';
                        }

                        return '${vehicle.typeLabel}: '
                            '${_formatPrice(price)} '
                            'đ/giờ';
                      }).toSet().join('\n'),
                      style: TextStyle(
                        color: cs.onPrimary,
                        height: 1.5,
                      ),
                    )
                  else
                    Text(
                      'Vui lòng chọn phương tiện',
                      style: TextStyle(
                        color: cs.onPrimary,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // =================================
            // CHỌN NHIỀU PHƯƠNG TIỆN
            // =================================

            Text(
              'Thông tin phương tiện',
              style: theme.textTheme.titleLarge,
            ),

            const SizedBox(height: 8),

            Text(
              'Chọn một hoặc nhiều phương tiện',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),

            const SizedBox(height: 12),

            if (_vehicles.isEmpty)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: cs.outlineVariant,
                  ),
                  borderRadius:
                      BorderRadius.circular(16),
                ),
                child: const Text(
                  'Bạn chưa có phương tiện nào.',
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: cs.outlineVariant,
                  ),
                  borderRadius:
                      BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    for (var i = 0;
                        i < _vehicles.length;
                        i++) ...[
                      _buildVehicleItem(
                        context,
                        _vehicles[i],
                      ),

                      if (i <
                          _vehicles.length - 1)
                        Divider(
                          height: 1,
                          color: cs.outlineVariant,
                        ),
                    ],
                  ],
                ),
              ),

            const SizedBox(height: 8),

            if (_vehicles.isNotEmpty)
              Text(
                'Đã chọn $selectedCount '
                'phương tiện',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),

            TextButton.icon(
              onPressed: _submitting
                  ? null
                  : _addVehicle,
              icon: const Icon(
                Icons.add_circle_outline,
              ),
              label: const Text(
                'Thêm phương tiện mới',
              ),
            ),

            const SizedBox(height: 24),

            // =================================
            // THỜI GIAN GỬI XE
            // =================================

            Text(
              'Thời gian gửi xe',
              style: theme.textTheme.titleLarge,
            ),

            const SizedBox(height: 12),

            TextFormField(
              controller: _hoursCtrl,
              enabled: !_submitting,
              keyboardType:
                  TextInputType.number,
              onChanged: (_) {
                setState(() {});
              },
              decoration: InputDecoration(
                labelText: 'Số giờ gửi',
                helperText: 'Từ 1 đến 24 giờ',
                suffixText: 'giờ',
                prefixIcon: const Icon(
                  Icons.schedule,
                ),
                border: border,
              ),
              validator: (value) {
                final hours = int.tryParse(
                  value?.trim() ?? '',
                );

                if (hours == null ||
                    hours < 1 ||
                    hours > 24) {
                  return 'Vui lòng nhập số giờ '
                      'từ 1 đến 24.';
                }

                return null;
              },
            ),

            if (selectedCount > 1) ...[
              const SizedBox(height: 8),

              Text(
                'Thời gian này áp dụng cho '
                'tất cả phương tiện đã chọn.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],

            const SizedBox(height: 24),

            // =================================
            // TỔNG TIỀN
            // =================================

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cs.primaryContainer
                    .withValues(alpha: 0.45),
                borderRadius:
                    BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tổng tiền dự kiến',
                  ),

                  const SizedBox(height: 8),

                  if (_loadingPrice)
                    const Center(
                      child:
                          CircularProgressIndicator(),
                    )
                  else if (_priceError != null)
                    Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          _priceError!,
                          style: TextStyle(
                            color: cs.error,
                          ),
                        ),

                        TextButton.icon(
                          onPressed: _loadPrices,
                          icon: const Icon(
                            Icons.refresh,
                          ),
                          label: const Text(
                            'Thử tải lại',
                          ),
                        ),
                      ],
                    )
                  else ...[
                    Text(
                      totalPrice == null
                          ? '—'
                          : '${_formatPrice(totalPrice)} đ',
                      style: theme.textTheme
                          .headlineSmall
                          ?.copyWith(
                        color: cs.primary,
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      '$selectedCount phương tiện · '
                      '$selectedCount chỗ đỗ',
                    ),

                    const SizedBox(height: 12),

                    // Chi tiết tiền từng xe.
                    for (final vehicle
                        in _selectedVehicles) ...[
                      _buildPriceItem(
                        context,
                        vehicle,
                      ),
                    ],

                    if (_selectedVehicles
                        .isNotEmpty) ...[
                      Divider(
                        height: 24,
                        color: cs.outlineVariant,
                      ),

                      for (final vehicle
                          in _selectedVehicles)
                        if (_dailyMaxPrices[
                                vehicle.id] !=
                            null)
                          Padding(
                            padding:
                                const EdgeInsets.only(
                              bottom: 4,
                            ),
                            child: Text(
                              '${vehicle.plate}: '
                              'Tối đa '
                              '${_formatPrice(
                                _dailyMaxPrices[
                                    vehicle.id]!,
                              )} đ/ngày',
                              style: theme
                                  .textTheme
                                  .bodySmall,
                            ),
                          ),
                    ],

                    const SizedBox(height: 8),

                    const Text(
                      'Giá chính thức được máy chủ '
                      'xác nhận khi đặt chỗ.',
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================
  // GIAO DIỆN TỪNG PHƯƠNG TIỆN
  // =========================================

  Widget _buildVehicleItem(
    BuildContext context,
    Vehicle vehicle,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final selected =
        _selectedVehicleIds.contains(vehicle.id);

    return CheckboxListTile(
      value: selected,
      onChanged: _submitting
          ? null
          : (value) {
              _toggleVehicle(
                vehicle.id,
                value ?? false,
              );
            },
      controlAffinity:
          ListTileControlAffinity.leading,
      contentPadding:
          const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 2,
      ),
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.circular(12),
      ),
      title: Text(
        vehicle.plate,
        style: theme.textTheme.bodyLarge
            ?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(vehicle.typeLabel),
      secondary: Icon(
        Icons.directions_car_outlined,
        color: selected
            ? cs.primary
            : cs.onSurfaceVariant,
      ),
    );
  }

  // =========================================
  // CHI TIẾT TIỀN TỪNG PHƯƠNG TIỆN
  // =========================================

  Widget _buildPriceItem(
    BuildContext context,
    Vehicle vehicle,
  ) {
    final hourlyPrice =
        _hourlyPrices[vehicle.id];

    final dailyMaxPrice =
        _dailyMaxPrices[vehicle.id];

    num? price;

    if (hourlyPrice != null &&
        dailyMaxPrice != null &&
        _hours >= 1 &&
        _hours <= 24) {
      price = min(
        hourlyPrice * _hours,
        dailyMaxPrice,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 4,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              vehicle.plate,
              overflow:
                  TextOverflow.ellipsis,
            ),
          ),

          const SizedBox(width: 12),

          Text(
            price == null
                ? '—'
                : '${_formatPrice(price)} đ',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}