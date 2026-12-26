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
  const BookingScreen({super.key, required this.lot});

  final ParkingLot lot;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _formKey = GlobalKey<FormState>();

  final _hoursCtrl = TextEditingController(text: '1');

  final _service = ParkingService();

  List<Vehicle> _vehicles = [];

  int? _vehicleId;

  bool _loading = true;
  bool _submitting = false;

  String? _error;

  int get _hours => int.tryParse(_hoursCtrl.text.trim()) ?? 0;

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

        if (!vehicles.any((v) => v.id == _vehicleId)) {
          _vehicleId = vehicles.isEmpty ? null : vehicles.first.id;
        }
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error =
              'Không thể tải danh sách xe. '
              'Vui lòng thử lại.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  // =========================================
  // THÊM PHƯƠNG TIỆN
  // =========================================

  Future<void> _addVehicle() async {
    if (_submitting) return;

    final vehicle = await Navigator.push<Vehicle>(
      context,
      MaterialPageRoute(builder: (_) => const VehicleFormScreen()),
    );

    if (!mounted || vehicle == null) {
      return;
    }

    setState(() {
      _vehicles.removeWhere((v) => v.id == vehicle.id);

      _vehicles.insert(0, vehicle);

      _vehicleId = vehicle.id;
    });

    showSnack(context, 'Đã thêm xe thành công.');
  }

  // =========================================
  // TẠO ĐƠN VÀ THANH TOÁN
  // =========================================

  Future<void> _submit() async {
    if (_submitting || _loading) {
      return;
    }

    if (!_vehicles.any((v) => v.id == _vehicleId)) {
      showSnack(
        context,
        'Vui lòng chọn xe hợp lệ hoặc '
        'thêm phương tiện.',
      );
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _submitting = true);

    try {
      // 1. Tạo đơn đặt chỗ
      final booking = await _service.createBooking(
        lotId: widget.lot.id,
        vehicleId: _vehicleId!,
        hours: _hours,
      );

      if (!mounted) return;

      // 2. Chuyển sang màn hình thanh toán QR
      final result = await Navigator.push<Booking>(
        context,
        MaterialPageRoute(builder: (_) => PaymentScreen(booking: booking)),
      );

      if (!mounted) return;

      // 3. Trả đơn mới nhất về màn hình trước
      Navigator.pop<Booking>(context, result ?? booking);
    } on ApiException catch (e) {
      if (mounted) {
        showSnack(context, e.message);
      }
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'Không thể đặt chỗ. '
          'Vui lòng thử lại.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  // =========================================
  // ĐỊNH DẠNG TIỀN
  // =========================================

  String _formatPrice(num value) {
    final digits = value.round().toString();

    return digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  }

  // =========================================
  // GIAO DIỆN CHÍNH
  // =========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final ready = !_loading && _error == null;

    return Scaffold(
      appBar: AppBar(title: const Text('Đặt chỗ gửi xe'), centerTitle: true),

      body: _buildBody(theme),

      // Nút xác nhận đặt chỗ
      bottomNavigationBar: ready
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: _submitting || _vehicleId == null ? null : _submit,

                  icon: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline),

                  label: Text(
                    _submitting ? 'Đang xử lý...' : 'Xác nhận đặt chỗ',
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

  Widget _buildBody(ThemeData theme) {
    final cs = theme.colorScheme;

    // Đang tải
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Lỗi tải phương tiện
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: cs.error),

              const SizedBox(height: 12),

              Text(_error!, textAlign: TextAlign.center),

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

    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(16));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),

      child: Form(
        key: _formKey,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            // =================================
            // THÔNG TIN BÃI XE
            // =================================

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),

              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius: BorderRadius.circular(20),
              ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    widget.lot.name,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: cs.onPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    widget.lot.address,
                    style: TextStyle(color: cs.onPrimary),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    '${_formatPrice(widget.lot.hourlyPrice)} đ/giờ',
                    style: TextStyle(color: cs.onPrimary),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // =================================
            // PHƯƠNG TIỆN
            // =================================
            Text('Thông tin phương tiện', style: theme.textTheme.titleLarge),

            const SizedBox(height: 12),

            if (_vehicles.isEmpty) ...[
              const Text('Bạn chưa có phương tiện nào.'),

              const SizedBox(height: 8),
            ] else
              DropdownButtonFormField<int>(
                key: ValueKey('vehicle-$_vehicleId'),

                initialValue: _vehicleId,

                isExpanded: true,

                decoration: InputDecoration(
                  labelText: 'Chọn xe',

                  prefixIcon: const Icon(Icons.directions_car_outlined),

                  border: border,
                ),

                items: [
                  for (final v in _vehicles)
                    DropdownMenuItem<int>(
                      value: v.id,

                      child: Text(
                        '${v.plate} · ${v.typeLabel}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],

                onChanged: _submitting
                    ? null
                    : (value) {
                        setState(() {
                          _vehicleId = value;
                        });
                      },

                validator: (value) {
                  if (value == null) {
                    return 'Vui lòng chọn xe.';
                  }

                  return null;
                },
              ),

            // Nút thêm phương tiện
            TextButton.icon(
              onPressed: _submitting ? null : _addVehicle,

              icon: const Icon(Icons.add_circle_outline),

              label: const Text('Thêm phương tiện mới'),
            ),

            const SizedBox(height: 24),

            // =================================
            // THỜI GIAN GỬI XE
            // =================================
            Text('Thời gian gửi xe', style: theme.textTheme.titleLarge),

            const SizedBox(height: 12),

            TextFormField(
              controller: _hoursCtrl,

              enabled: !_submitting,

              keyboardType: TextInputType.number,

              onChanged: (_) {
                setState(() {});
              },

              decoration: InputDecoration(
                labelText: 'Số giờ gửi',

                helperText: 'Từ 1 đến 24 giờ',

                suffixText: 'giờ',

                prefixIcon: const Icon(Icons.schedule),

                border: border,
              ),

              validator: (value) {
                final hours = int.tryParse(value?.trim() ?? '');

                if (hours == null || hours < 1 || hours > 24) {
                  return 'Vui lòng nhập số giờ '
                      'từ 1 đến 24.';
                }

                return null;
              },
            ),

            const SizedBox(height: 24),

            // =================================
            // TỔNG TIỀN
            // =================================
            Container(
              width: double.infinity,

              padding: const EdgeInsets.all(16),

              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.45),

                borderRadius: BorderRadius.circular(16),
              ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  const Text('Tổng tiền dự kiến'),

                  const SizedBox(height: 8),

                  Text(
                    _hours >= 1 && _hours <= 24
                        ? '${_formatPrice(widget.lot.hourlyPrice * _hours)} đ'
                        : '—',

                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: cs.primary,

                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Giá chính thức do máy chủ '
                    'xác nhận khi đặt chỗ.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
