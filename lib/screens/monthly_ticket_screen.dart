import 'package:flutter/material.dart';

import '../models/parking_lot.dart';
import '../models/vehicle.dart';
import '../services/parking_service.dart';

class MonthlyTicketScreen extends StatefulWidget {
  const MonthlyTicketScreen({
    super.key,
    required this.lot,
  });

  final ParkingLot lot;

  @override
  State<MonthlyTicketScreen> createState() =>
      _MonthlyTicketScreenState();
}

class _MonthlyTicketScreenState
    extends State<MonthlyTicketScreen> {
  final ParkingService _service = ParkingService();

  List<Vehicle> _vehicles = [];
  List<Map<String, dynamic>> _tickets = [];

  int? _selectedVehicleId;
  int? _renewingTicketId;

  int _months = 1;

  bool _loadingVehicles = true;
  bool _loadingTickets = true;
  bool _registering = false;

  String? _vehicleError;
  String? _ticketError;

  DateTime get _startDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime get _endDate =>
      _addMonths(_startDate, _months);

  DateTime _addMonths(DateTime date, int months) {
    final firstDay = DateTime(
      date.year,
      date.month + months,
      1,
    );

    final lastDay = DateTime(
      firstDay.year,
      firstDay.month + 1,
      0,
    ).day;

    final day = date.day > lastDay
        ? lastDay
        : date.day;

    return DateTime(
      firstDay.year,
      firstDay.month,
      day,
    );
  }

  @override
  void initState() {
    super.initState();

    _loadVehicles();
    _loadTickets();
  }

  // =========================================
  // TẢI DANH SÁCH XE
  // =========================================

  Future<void> _loadVehicles() async {
    if (mounted) {
      setState(() {
        _loadingVehicles = true;
        _vehicleError = null;
      });
    }

    try {
      final vehicles =
          await _service.getVehicles();

      if (!mounted) return;

      setState(() {
        _vehicles = vehicles;

        final selectedStillExists =
            vehicles.any(
              (v) => v.id == _selectedVehicleId,
            );

        if (!selectedStillExists) {
          _selectedVehicleId = vehicles.isEmpty
              ? null
              : vehicles.first.id;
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
  // TẢI DANH SÁCH VÉ THÁNG
  // =========================================

  Future<void> _loadTickets() async {
    if (mounted) {
      setState(() {
        _loadingTickets = true;
        _ticketError = null;
      });
    }

    try {
      final tickets =
          await _service.getMonthlyTickets();

      if (!mounted) return;

      setState(() {
        _tickets = tickets
            .where((ticket) {
              final lotId =
                  ticket['bai_xe_id'];

              if (lotId != null) {
                return lotId.toString() ==
                    widget.lot.id.toString();
              }

              return ticket['ten_bai'] ==
                  widget.lot.name;
            })
            .map(
              (ticket) =>
                  Map<String, dynamic>.from(
                    ticket,
                  ),
            )
            .toList();

        _loadingTickets = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _ticketError = _errorMessage(e);
        _loadingTickets = false;
      });
    }
  }

  // =========================================
  // XỬ LÝ NGÀY VÀ TRẠNG THÁI
  // =========================================

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;

    final parsed =
        DateTime.tryParse(value.toString());

    if (parsed == null) return null;

    return DateTime(
      parsed.year,
      parsed.month,
      parsed.day,
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _formatApiDate(dynamic value) {
    final date = _parseDate(value);

    return date == null
        ? 'Chưa xác định'
        : _formatDate(date);
  }

  int? _remainingDays(
    Map<String, dynamic> ticket,
  ) {
    final endDate =
        _parseDate(ticket['ngay_het_han']);

    if (endDate == null) return null;

    return endDate
        .difference(_startDate)
        .inDays;
  }

  bool _isExpired(
    Map<String, dynamic> ticket,
  ) {
    final days = _remainingDays(ticket);

    return ticket['trang_thai'] ==
            'het_han' ||
        (days != null && days <= 0);
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'hieu_luc':
        return 'Còn hiệu lực';
      case 'het_han':
        return 'Đã hết hạn';
      case 'da_huy':
        return 'Đã hủy';
      default:
        return status;
    }
  }

  String _errorMessage(Object error) {
    return error
        .toString()
        .replaceFirst('Exception: ', '')
        .replaceFirst('ApiException: ', '');
  }

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    final messenger =
        ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Colors.red.shade700
            : Colors.green.shade700,
      ),
    );
  }

  // =========================================
  // ĐĂNG KÝ VÉ THÁNG
  // =========================================

  Future<void> _register() async {
    if (_registering) return;

    if (_selectedVehicleId == null) {
      _showMessage(
        'Vui lòng chọn phương tiện.',
        isError: true,
      );

      return;
    }

    setState(() {
      _registering = true;
    });

    try {
      await _service.createMonthlyTicket(
        vehicleId: _selectedVehicleId!,
        lotId: widget.lot.id,
        months: _months,
        paymentMethod: 'tien_mat',
      );

      if (!mounted) return;

      _showMessage(
        'Đăng ký vé tháng thành công!',
      );

      await _loadTickets();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        _errorMessage(e),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _registering = false;
        });
      }
    }
  }

  // =========================================
  // HỘP THOẠI GIA HẠN
  // =========================================

  Future<void> _showRenewDialog(
    Map<String, dynamic> ticket,
  ) async {
    final ticketId = int.tryParse(
      ticket['id'].toString(),
    );

    if (ticketId == null) {
      _showMessage(
        'Không xác định được mã vé.',
        isError: true,
      );

      return;
    }

    int selectedMonths = 1;

    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text(
                'Gia hạn vé tháng',
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    'Biển số: ${ticket['bien_so'] ?? 'Không xác định'}',
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Hết hạn: ${_formatApiDate(ticket['ngay_het_han'])}',
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'Chọn số tháng gia hạn',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  Row(
                    children: [
                      IconButton(
                        onPressed: selectedMonths > 1
                            ? () {
                                setDialogState(() {
                                  selectedMonths--;
                                });
                              }
                            : null,
                        icon: const Icon(
                          Icons.remove_circle_outline,
                        ),
                      ),

                      Expanded(
                        child: Text(
                          '$selectedMonths tháng',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge,
                        ),
                      ),

                      IconButton(
                        onPressed: selectedMonths < 12
                            ? () {
                                setDialogState(() {
                                  selectedMonths++;
                                });
                              }
                            : null,
                        icon: const Icon(
                          Icons.add_circle_outline,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'Thanh toán bằng tiền mặt tại bãi xe.',
                  ),
                ],
              ),

              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(
                      dialogContext,
                    );
                  },
                  child: const Text('Hủy'),
                ),

                FilledButton(
                  onPressed: () {
                    Navigator.pop(
                      dialogContext,
                      selectedMonths,
                    );
                  },
                  child: const Text(
                    'Xác nhận',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != null && mounted) {
      await _renewTicket(
        ticketId,
        result,
      );
    }
  }

  // =========================================
  // GỌI API GIA HẠN
  // =========================================

  Future<void> _renewTicket(
    int ticketId,
    int months,
  ) async {
    if (_renewingTicketId != null) {
      return;
    }

    setState(() {
      _renewingTicketId = ticketId;
    });

    try {
      await _service.renewMonthlyTicket(
        ticketId: ticketId,
        months: months,
        paymentMethod: 'tien_mat',
      );

      if (!mounted) return;

      _showMessage(
        'Gia hạn vé tháng thành công!',
      );

      await _loadTickets();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        _errorMessage(e),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _renewingTicketId = null;
        });
      }
    }
  }

  // =========================================
  // DÒNG THÔNG TIN VÉ
  // =========================================

  Widget _ticketRow(
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 10,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label),
          ),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================
  // THẺ VÉ THÁNG
  // =========================================

  Widget _buildTicketCard(
    Map<String, dynamic> ticket,
    ColorScheme cs,
  ) {
    final ticketId = int.tryParse(
      ticket['id'].toString(),
    );

    final days = _remainingDays(ticket);

    final status =
        ticket['trang_thai']?.toString() ??
        '';

    final cancelled = status == 'da_huy';

    final expired = !cancelled &&
        _isExpired(ticket);

    final warning = !cancelled &&
        !expired &&
        days != null &&
        days <= 7;

    final statusColor = cancelled
        ? Colors.grey
        : expired
        ? cs.error
        : Colors.green.shade700;

    final statusText = cancelled
        ? 'Đã hủy'
        : expired
        ? 'Đã hết hạn'
        : _statusLabel(status);

    final renewing =
        _renewingTicketId == ticketId;

    final price = double.tryParse(
      ticket['gia']?.toString() ?? '',
    );

    final priceText = price == null
        ? 'Chưa xác định'
        : '${price.toStringAsFixed(0)} VNĐ';

    return Card(
      margin: const EdgeInsets.only(
        bottom: 16,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.confirmation_number_outlined,
                  color: cs.primary,
                  size: 30,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    'Vé tháng #${ticket['id'] ?? '---'}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                    decoration: BoxDecoration(
                      color: statusColor
                          .withValues(alpha: 0.12),
                      borderRadius:
                          BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const Divider(height: 32),

            _ticketRow(
              'Biển số xe',
              '${ticket['bien_so'] ?? 'Chưa xác định'}',
            ),

            _ticketRow(
              'Bãi xe',
              '${ticket['ten_bai'] ?? widget.lot.name}',
            ),

            _ticketRow(
              'Ngày bắt đầu',
              _formatApiDate(
                ticket['ngay_bat_dau'],
              ),
            ),

            _ticketRow(
              'Ngày hết hạn',
              _formatApiDate(
                ticket['ngay_het_han'],
              ),
            ),

            _ticketRow(
              'Thời gian còn lại',
              days == null
                  ? 'Chưa xác định'
                  : days <= 0
                  ? '0 ngày'
                  : '$days ngày',
            ),

            _ticketRow(
              'Giá vé',
              priceText,
            ),

            if (warning || expired) ...[
              const SizedBox(height: 8),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: expired
                      ? cs.errorContainer
                      : Colors.orange.withValues(
                          alpha: 0.12,
                        ),
                  borderRadius:
                      BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: expired
                          ? cs.error
                          : Colors.orange.shade800,
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Text(
                        expired
                            ? 'Vé tháng đã hết hạn. Vui lòng gia hạn để tiếp tục sử dụng.'
                            : 'Vé tháng chỉ còn $days ngày. Hãy gia hạn sớm!',
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (!cancelled) ...[
              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _renewingTicketId != null
                      ? null
                      : () => _showRenewDialog(
                          ticket,
                        ),
                  icon: renewing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child:
                              CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                        )
                      : const Icon(
                          Icons.autorenew,
                        ),
                  label: Text(
                    renewing
                        ? 'Đang gia hạn...'
                        : 'Gia hạn vé tháng',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // =========================================
  // DANH SÁCH VÉ THÁNG
  // =========================================

  Widget _buildTicketList(ColorScheme cs) {
    if (_loadingTickets) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_ticketError != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                _ticketError!,
                style: TextStyle(
                  color: cs.error,
                ),
              ),

              TextButton.icon(
                onPressed: _loadTickets,
                icon: const Icon(
                  Icons.refresh,
                ),
                label: const Text(
                  'Thử lại',
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_tickets.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                size: 42,
                color: cs.outline,
              ),

              const SizedBox(height: 10),

              const Text(
                'Bạn chưa đăng ký vé tháng tại bãi xe này.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: _tickets
          .map(
            (ticket) => _buildTicketCard(
              ticket,
              cs,
            ),
          )
          .toList(),
    );
  }

  // =========================================
  // CHỌN XE
  // =========================================

  Widget _buildVehicleSelector(
    ColorScheme cs,
  ) {
    if (_loadingVehicles) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
              ),
            ),

            SizedBox(width: 12),

            Text(
              'Đang tải danh sách xe...',
            ),
          ],
        ),
      );
    }

    if (_vehicleError != null) {
      return Column(
        children: [
          Text(
            _vehicleError!,
            style: TextStyle(
              color: cs.error,
            ),
          ),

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
        style: TextStyle(
          color: cs.error,
        ),
      );
    }

    return DropdownButtonFormField<int>(
      initialValue: _selectedVehicleId,
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon: const Icon(
          Icons.directions_car_outlined,
        ),
        border: OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(12),
        ),
      ),
      items: _vehicles.map((vehicle) {
        return DropdownMenuItem<int>(
          value: vehicle.id,
          child: Text(
            vehicle.plate,
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: _registering
          ? null
          : (value) {
              setState(() {
                _selectedVehicleId = value;
              });
            },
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

      appBar: AppBar(
        title: const Text('Vé tháng'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _loadTickets,
            icon: const Icon(Icons.refresh),
            tooltip: 'Làm mới vé tháng',
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            _loadVehicles(),
            _loadTickets(),
          ]);
        },

        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // THÔNG TIN BÃI XE

            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius:
                    BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.local_parking_rounded,
                    size: 36,
                    color: cs.primary,
                  ),

                  const SizedBox(width: 16),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.lot.name,
                          style: theme
                              .textTheme
                              .titleLarge
                              ?.copyWith(
                                fontWeight:
                                    FontWeight.bold,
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

            // DANH SÁCH VÉ

            Text(
              'Vé tháng của bạn',
              style: theme.textTheme.titleLarge
                  ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),

            const SizedBox(height: 16),

            _buildTicketList(cs),

            const SizedBox(height: 20),

            // FORM ĐĂNG KÝ

            Text(
              'Đăng ký vé tháng mới',
              style: theme.textTheme.titleLarge
                  ?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),

            const SizedBox(height: 16),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Xe đăng ký',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    _buildVehicleSelector(cs),

                    const Divider(height: 32),

                    const Text(
                      'Ngày bắt đầu',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.calendar_today_outlined,
                      ),
                      title: Text(
                        _formatDate(_startDate),
                      ),
                      subtitle: const Text(
                        'Vé bắt đầu từ ngày đăng ký',
                      ),
                    ),

                    const Divider(),

                    const Text(
                      'Thời hạn đăng ký',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    Row(
                      children: [
                        const Expanded(
                          child: Text('Số tháng'),
                        ),

                        IconButton(
                          onPressed: _months > 1 &&
                                  !_registering
                              ? () {
                                  setState(() {
                                    _months--;
                                  });
                                }
                              : null,
                          icon: const Icon(
                            Icons.remove_circle_outline,
                          ),
                        ),

                        Text(
                          '$_months',
                          style: theme
                              .textTheme
                              .titleLarge,
                        ),

                        IconButton(
                          onPressed: _months < 12 &&
                                  !_registering
                              ? () {
                                  setState(() {
                                    _months++;
                                  });
                                }
                              : null,
                          icon: const Icon(
                            Icons.add_circle_outline,
                          ),
                        ),
                      ],
                    ),

                    const Divider(),

                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Ngày hết hạn dự kiến',
                          ),
                        ),

                        Text(
                          _formatDate(_endDate),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),

                    const Divider(height: 32),

                    const Text(
                      'Phương thức thanh toán',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.payments_outlined,
                      ),
                      title: Text('Tiền mặt'),
                      subtitle: Text(
                        'Thanh toán tại bãi xe',
                      ),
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
                borderRadius:
                    BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tổng tiền',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  Text('Chưa xác định'),
                ],
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),

      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: _registering ||
                      _loadingVehicles ||
                      _vehicles.isEmpty ||
                      _selectedVehicleId == null
                  ? null
                  : _register,

              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(16),
                ),
              ),

              child: _registering
                  ? const Row(
                      mainAxisAlignment:
                          MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child:
                              CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                        ),

                        SizedBox(width: 12),

                        Text('Đang đăng ký...'),
                      ],
                    )
                  : const Text(
                      'Xác nhận đăng ký',
                      style: TextStyle(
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