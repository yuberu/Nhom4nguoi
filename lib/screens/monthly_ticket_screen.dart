import 'package:flutter/material.dart';

import '../models/parking_lot.dart';
import '../models/vehicle.dart';
import '../services/parking_service.dart';

class MonthlyTicketScreen extends StatefulWidget {
  const MonthlyTicketScreen({super.key, required this.lot});

  final ParkingLot lot;

  @override
  State<MonthlyTicketScreen> createState() => _MonthlyTicketScreenState();
}

class _MonthlyTicketScreenState extends State<MonthlyTicketScreen> {
  final ParkingService _service = ParkingService();

  List<Vehicle> _vehicles = [];

  int? _selectedVehicleId;

  int _months = 1;

  bool _loadingVehicles = true;

  bool _registering = false;

  String? _vehicleError;

  Map<String, dynamic>? _createdTicket;

  @override
  void initState() {
    super.initState();

    _loadVehicles();
  }

  // =========================================
  // TẢI DANH SÁCH XE
  // =========================================

  Future<void> _loadVehicles() async {
    setState(() {
      _loadingVehicles = true;
      _vehicleError = null;
    });

    try {
      final vehicles = await _service.getVehicles();

      if (!mounted) return;

      setState(() {
        _vehicles = vehicles;

        if (vehicles.isNotEmpty) {
          _selectedVehicleId = vehicles.first.id;
        }

        _loadingVehicles = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _vehicleError = _errorMessage(e);
        _loadingVehicles = false;
      });
    }
  }

  // =========================================
  // ĐỊNH DẠNG NGÀY
  // =========================================

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _formatApiDate(dynamic value) {
    if (value == null) {
      return 'Chưa xác định';
    }

    final date = DateTime.tryParse(value.toString());

    if (date == null) {
      return value.toString();
    }

    return _formatDate(date);
  }

  DateTime get _startDate {
    final now = DateTime.now();

    return DateTime(now.year, now.month, now.day);
  }

  DateTime get _endDate {
    final firstDay = DateTime(_startDate.year, _startDate.month + _months, 1);

    final lastDay = DateTime(firstDay.year, firstDay.month + 1, 0).day;

    final day = _startDate.day > lastDay ? lastDay : _startDate.day;

    return DateTime(firstDay.year, firstDay.month, day);
  }

  // =========================================
  // XỬ LÝ LỖI
  // =========================================

  String _errorMessage(Object error) {
    return error
        .toString()
        .replaceFirst('Exception: ', '')
        .replaceFirst('ApiException: ', '');
  }

  void _showMessage(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  // =========================================
  // ĐĂNG KÝ VÉ THÁNG
  // =========================================

  Future<void> _register() async {
    if (_registering) return;

    if (_selectedVehicleId == null) {
      _showMessage('Vui lòng chọn phương tiện.', isError: true);

      return;
    }

    setState(() {
      _registering = true;
    });

    try {
      final ticket = await _service.createMonthlyTicket(
        vehicleId: _selectedVehicleId!,
        lotId: widget.lot.id,
        months: _months,
        paymentMethod: 'tien_mat',
      );

      if (!mounted) return;

      setState(() {
        _createdTicket = ticket;
      });

      _showMessage('Đăng ký vé tháng thành công!');
    } catch (e) {
      if (!mounted) return;

      _showMessage(_errorMessage(e), isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _registering = false;
        });
      }
    }
  }

  // =========================================
  // GIAO DIỆN CHỌN XE
  // =========================================

  Widget _buildVehicleSelector(ColorScheme cs) {
    if (_loadingVehicles) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text('Đang tải danh sách xe...'),
          ],
        ),
      );
    }

    if (_vehicleError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_vehicleError!, style: TextStyle(color: cs.error)),
          TextButton.icon(
            onPressed: _loadVehicles,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại'),
          ),
        ],
      );
    }

    if (_vehicles.isEmpty) {
      return Text(
        'Bạn chưa có phương tiện. '
        'Hãy thêm xe trong mục Xe.',
        style: TextStyle(color: cs.error),
      );
    }

    return DropdownButtonFormField<int>(
      initialValue: _selectedVehicleId,
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.directions_car_outlined),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      items: _vehicles.map((vehicle) {
        return DropdownMenuItem<int>(
          value: vehicle.id,
          child: Text(vehicle.plate, overflow: TextOverflow.ellipsis),
        );
      }).toList(),
      onChanged: _registering || _createdTicket != null
          ? null
          : (value) {
              setState(() {
                _selectedVehicleId = value;
              });
            },
    );
  }

  // =========================================
  // THẺ VÉ ĐĂNG KÝ THÀNH CÔNG
  // =========================================

  Widget _buildCreatedTicket(ColorScheme cs) {
    final ticket = _createdTicket!;

    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle_rounded, color: cs.primary, size: 30),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Đăng ký thành công',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const Divider(height: 28),
          _ticketRow(
            'Mã vé',
            '${ticket['id'] ?? ticket['ve_id'] ?? 'Chưa xác định'}',
          ),
          _ticketRow('Ngày bắt đầu', _formatApiDate(ticket['ngay_bat_dau'])),
          _ticketRow('Ngày hết hạn', _formatApiDate(ticket['ngay_het_han'])),
          _ticketRow(
            'Trạng thái',
            '${ticket['trang_thai'] ?? 'Chưa xác định'}',
          ),
        ],
      ),
    );
  }

  Widget _ticketRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================
  // GIAO DIỆN CHÍNH
  // =========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final cs = theme.colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,

      appBar: AppBar(title: const Text('Đăng ký vé tháng'), centerTitle: true),

      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // THÔNG TIN BÃI XE

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(Icons.local_parking_rounded, size: 36, color: cs.primary),

                const SizedBox(width: 16),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.lot.name,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(widget.lot.address),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          Text(
            'Thông tin đăng ký',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 16),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Xe đăng ký',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 12),

                  _buildVehicleSelector(cs),

                  const Divider(height: 32),

                  const Text(
                    'Ngày bắt đầu',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),

                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today_outlined),
                    title: Text(_formatDate(_startDate)),
                    subtitle: const Text('Vé bắt đầu từ ngày đăng ký'),
                  ),

                  const Divider(),

                  const Text(
                    'Thời hạn đăng ký',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),

                  Row(
                    children: [
                      const Expanded(child: Text('Số tháng')),

                      IconButton(
                        onPressed:
                            _months > 1 &&
                                !_registering &&
                                _createdTicket == null
                            ? () {
                                setState(() {
                                  _months--;
                                });
                              }
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                      ),

                      Text('$_months', style: theme.textTheme.titleLarge),

                      IconButton(
                        onPressed:
                            _months < 12 &&
                                !_registering &&
                                _createdTicket == null
                            ? () {
                                setState(() {
                                  _months++;
                                });
                              }
                            : null,
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),

                  const Divider(),

                  Row(
                    children: [
                      const Expanded(child: Text('Ngày hết hạn dự kiến')),

                      Text(
                        _formatDate(_endDate),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),

                  const Divider(height: 32),

                  const Text(
                    'Phương thức thanh toán',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 8),

                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.payments_outlined),
                    title: Text('Tiền mặt'),
                    subtitle: Text('Thanh toán tại bãi xe'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Text(
                    'Tổng tiền',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Text('Chưa xác định'),
              ],
            ),
          ),

          if (_createdTicket != null) _buildCreatedTicket(cs),

          const SizedBox(height: 20),
        ],
      ),

      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SizedBox(
            height: 54,
            child: FilledButton(
              onPressed:
                  _registering ||
                      _loadingVehicles ||
                      _vehicles.isEmpty ||
                      _createdTicket != null
                  ? null
                  : _register,

              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),

              child: _registering
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),

                        SizedBox(width: 12),

                        Text('Đang đăng ký...'),
                      ],
                    )
                  : Text(
                      _createdTicket != null
                          ? 'Đã đăng ký thành công'
                          : 'Xác nhận đăng ký',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
