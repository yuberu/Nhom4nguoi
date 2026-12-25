import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/validators.dart';
import '../models/booking.dart';
import '../models/parking_lot.dart';
import '../models/vehicle.dart';
import '../services/parking_service.dart';
import '../widgets/snack.dart';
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
        if (!data.any((v) => v.id == _vehicleId)) {
          _vehicleId = data.isNotEmpty ? data.first.id : null;
        }
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Không thể tải danh sách xe. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addVehicle() async {
    if (_submitting) return;
    final vehicle = await Navigator.push<Vehicle>(
      context,
      MaterialPageRoute(builder: (_) => const VehicleFormScreen()),
    );
    if (!mounted || vehicle == null) return;
    setState(() {
      final exists = _vehicles.any((v) => v.id == vehicle.id);
      if (!exists) _vehicles.insert(0, vehicle);
      _vehicleId = vehicle.id;
    });
    showSnack(context, 'Đã thêm xe thành công.');
  }

  Future<void> _submit() async {
    if (_submitting || _loading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_vehicles.any((v) => v.id == _vehicleId)) {
      showSnack(context, 'Vui lòng chọn xe hợp lệ.');
      return;
    }
    setState(() => _submitting = true);
    try {
      final booking = await _service.createBooking(
        lotId: widget.lot.id,
        vehicleId: _vehicleId!,
        hours: int.parse(_hoursCtrl.text.trim()),
      );
      if (!mounted) return;
      Navigator.pop<Booking>(context, booking);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) {
        showSnack(context, 'Có lỗi xảy ra khi đặt chỗ. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ready = !_loading && _error == null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đặt chỗ gửi xe'),
        centerTitle: true,
      ),
      body: _buildBody(),
      bottomNavigationBar: ready
          ? Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              child: SafeArea(
                child: SizedBox(
                  height: 54,
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _submitting ? null : _submit,
                    icon: _submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_circle_outline),
                    label: Text(_submitting ? 'Đang xử lý...' : 'Xác nhận đặt chỗ'),
                    style: FilledButton.styleFrom(
                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildBody() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    if (_loading) return const Center(child: CircularProgressIndicator());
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

    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: cs.outlineVariant),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: cs.onPrimary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(Icons.local_parking_rounded, size: 36, color: cs.onPrimary),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.lot.name, style: theme.textTheme.titleMedium?.copyWith(
                          color: cs.onPrimary, fontWeight: FontWeight.bold,
                        )),
                        const SizedBox(height: 6),
                        Text(widget.lot.address, style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onPrimary.withValues(alpha: 0.9),
                        )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Text('Thông tin phương tiện', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Chọn xe bạn muốn gửi tại bãi xe.', style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 14),
            if (_vehicles.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: Column(
                  children: [
                    Icon(Icons.directions_car_outlined, size: 44, color: cs.primary),
                    const SizedBox(height: 10),
                    const Text('Bạn chưa có phương tiện nào.'),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _submitting ? null : _addVehicle,
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text('Thêm xe mới'),
                    ),
                  ],
                ),
              )
            else ...[
              DropdownButtonFormField<int>(
                key: ValueKey('vehicle-$_vehicleId-${_vehicles.length}'),
                initialValue: _vehicleId,
                isExpanded: true,
                borderRadius: BorderRadius.circular(16),
                decoration: InputDecoration(
                  labelText: 'Chọn xe',
                  prefixIcon: Icon(Icons.directions_car_outlined, color: cs.primary),
                  filled: true,
                  fillColor: cs.surfaceContainerLow,
                  border: border,
                  enabledBorder: border,
                  focusedBorder: border.copyWith(borderSide: BorderSide(color: cs.primary, width: 2)),
                ),
                items: [
                  for (final v in _vehicles)
                    DropdownMenuItem<int>(
                      value: v.id,
                      child: Text('${v.plate} · ${v.typeLabel}', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _submitting ? null : (value) => setState(() => _vehicleId = value),
                validator: (value) => value == null ? 'Vui lòng chọn xe.' : null,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _submitting ? null : _addVehicle,
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('Thêm phương tiện mới'),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text('Thời gian gửi xe', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Nhập số giờ dự kiến gửi xe.', style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 14),
            TextFormField(
              controller: _hoursCtrl,
              enabled: !_submitting,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Số giờ gửi',
                suffixText: 'giờ',
                prefixIcon: Icon(Icons.schedule_rounded, color: cs.primary),
                filled: true,
                fillColor: cs.surfaceContainerLow,
                border: border,
                enabledBorder: border,
                focusedBorder: border.copyWith(borderSide: BorderSide(color: cs.primary, width: 2)),
              ),
              validator: Validators.hours,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: cs.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Kiểm tra phương tiện và thời gian gửi xe trước khi xác nhận đặt chỗ.',
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                    ),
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
