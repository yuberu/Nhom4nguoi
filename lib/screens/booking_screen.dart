
import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/validators.dart';
import '../models/booking.dart';
import '../models/parking_lot.dart';
import '../models/vehicle.dart';
import '../services/parking_service.dart';
import '../widgets/snack.dart';
import 'vehicle_form_screen.dart';

/// Màn hình 7: Đặt chỗ tại bãi xe.
/// Chỉ pop trả về Booking khi Backend tạo đặt chỗ thành công.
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

  int? _vehicleId;

  bool _loading = true;
  bool _submitting = false;

  String? _error;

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

  /// Tải danh sách xe của khách hàng từ Backend.
  Future<void> _loadVehicles() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await _service.getVehicles();

      if (!mounted) return;

      setState(() {
        _vehicles = data;

        // Chỉ giữ xe đã tồn tại trong danh sách.
        if (data.any((v) => v.id == _vehicleId)) {
          // Giữ nguyên xe đang chọn.
        } else {
          _vehicleId = data.isNotEmpty ? data.first.id : null;
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Không thể tải danh sách xe. Vui lòng thử lại.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  /// Thêm xe mới.
  Future<void> _addVehicle() async {
    if (_submitting) return;

    final vehicle = await Navigator.push<Vehicle>(
      context,
      MaterialPageRoute(
        builder: (_) => const VehicleFormScreen(),
      ),
    );

    if (!mounted || vehicle == null) return;

    setState(() {
      // Tránh thêm trùng xe vào danh sách.
      final exists = _vehicles.any(
        (v) => v.id == vehicle.id,
      );

      if (!exists) {
        _vehicles.insert(0, vehicle);
      }

      _vehicleId = vehicle.id;
    });

    showSnack(context, 'Đã thêm xe thành công.');
  }

  /// Xác nhận đặt chỗ.
  Future<void> _submit() async {
    // Chặn gửi nhiều lần.
    if (_submitting || _loading) return;

    if (!_formKey.currentState!.validate()) return;

    // Kiểm tra xe được chọn.
    final selectedVehicle = _vehicles.where(
      (v) => v.id == _vehicleId,
    );

    if (selectedVehicle.isEmpty) {
      showSnack(context, 'Vui lòng chọn xe hợp lệ.');
      return;
    }

    setState(() {
      _submitting = true;
    });

    try {
      final booking = await _service.createBooking(
        lotId: widget.lot.id,
        vehicleId: _vehicleId!,
        hours: int.parse(_hoursCtrl.text.trim()),
      );

      if (!mounted) return;

      // Chỉ trả kết quả khi API thành công.
      Navigator.pop<Booking>(context, booking);
    } on ApiException catch (e) {
      if (!mounted) return;

      showSnack(context, e.message);
    } catch (_) {
      if (!mounted) return;

      showSnack(
        context,
        'Có lỗi xảy ra khi đặt chỗ. Vui lòng thử lại.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Đặt chỗ – ${widget.lot.name}'),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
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
              const Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.red,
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

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Thông tin bãi xe.
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.local_parking,
                  size: 32,
                ),
                title: Text(
                  widget.lot.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(widget.lot.address),
              ),
            ),

            const SizedBox(height: 24),

            // Chọn xe.
            Text(
              'Thông tin phương tiện',
              style: Theme.of(context).textTheme.titleMedium,
            ),

            const SizedBox(height: 12),

            if (_vehicles.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.directions_car_outlined,
                        size: 40,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Bạn chưa có phương tiện nào.',
                        textAlign: TextAlign.center,
                      ),
                      TextButton.icon(
                        onPressed: _submitting
                            ? null
                            : _addVehicle,
                        icon: const Icon(Icons.add),
                        label: const Text('Thêm xe mới'),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              DropdownButtonFormField<int>(
                key: ValueKey(
                  'vehicle-$_vehicleId-${_vehicles.length}',
                ),
                initialValue: _vehicleId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Chọn xe',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(
                    Icons.directions_car_outlined,
                  ),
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

              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _submitting ? null : _addVehicle,
                  icon: const Icon(Icons.add),
                  label: const Text('Thêm xe mới'),
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Thời gian gửi.
            Text(
              'Thời gian gửi xe',
              style: Theme.of(context).textTheme.titleMedium,
            ),

            const SizedBox(height: 12),

            TextFormField(
              controller: _hoursCtrl,
              enabled: !_submitting,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Số giờ gửi',
                suffixText: 'giờ',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.schedule),
              ),
              validator: Validators.hours,
            ),

            const SizedBox(height: 28),

            // Nút xác nhận.
            FilledButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.check),
              label: Text(
                _submitting
                    ? 'Đang xử lý...'
                    : 'Xác nhận đặt chỗ',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
