import 'package:flutter/material.dart';

import '../models/parking_lot.dart';
import '../models/vehicle.dart';
import '../services/parking_service.dart';

class MonthlyTicketScreen extends StatefulWidget {
  const MonthlyTicketScreen({
    super.key,
    this.lot,
  });

  final ParkingLot? lot;

  @override
  State<MonthlyTicketScreen> createState() =>
      _MonthlyTicketScreenState();
}

class _MonthlyTicketScreenState
    extends State<MonthlyTicketScreen> {
  final ParkingService _service = ParkingService();

  bool _loading = true;
  bool _submitting = false;
  bool _loadingPrice = false;

  String? _error;
  String? _priceError;

  List<Map<String, dynamic>> _tickets = [];
  List<Vehicle> _vehicles = [];
  List<ParkingLot> _lots = [];

  int? _selectedVehicleId;
  int? _selectedLotId;
  int _months = 1;

  num? _monthlyPrice;
  int _priceRequest = 0;

  num? get _totalPrice =>
      _monthlyPrice == null
          ? null
          : _monthlyPrice! * _months;

  @override
  void initState() {
    super.initState();

    _selectedLotId = widget.lot?.id;

    _loadData();
  }

  // =========================================
  // TẢI DỮ LIỆU
  // =========================================

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final tickets =
          await _service.getMonthlyTickets();

      final vehicles =
          await _service.getVehicles();

      final lots =
          await _service.getLots();

      if (!mounted) return;

      setState(() {
        _tickets = tickets;
        _vehicles = vehicles;
        _lots = lots;

        if (!_vehicles.any(
          (vehicle) =>
              vehicle.id == _selectedVehicleId,
        )) {
          _selectedVehicleId = null;
        }

        if (!_lots.any(
          (lot) => lot.id == _selectedLotId,
        )) {
          _selectedLotId = null;
        }

        _loading = false;
      });

      await _loadPrice();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = _message(e);
        _loading = false;
      });
    }
  }

  String _message(Object e) {
    return e
        .toString()
        .replaceFirst('Exception: ', '');
  }

  int? _asInt(dynamic value) {
    if (value == null) return null;

    return int.tryParse(value.toString());
  }

  num? _asNum(dynamic value) {
    if (value == null) return null;

    return num.tryParse(value.toString());
  }

  // =========================================
  // ĐỊNH DẠNG TIỀN
  // =========================================

  String _money(dynamic value) {
    final number = _asNum(value);

    if (number == null || !number.isFinite) {
      return '---';
    }

    final digits = number.toInt().toString();
    final result = StringBuffer();

    for (var i = 0; i < digits.length; i++) {
      result.write(digits[i]);

      final remaining =
          digits.length - i - 1;

      if (remaining > 0 &&
          remaining % 3 == 0) {
        result.write('.');
      }
    }

    return '${result.toString()} đ';
  }

  // =========================================
  // LẤY GIÁ VÉ THÁNG
  // =========================================

  Future<void> _loadPrice() async {
    final vehicleId = _selectedVehicleId;
    final lotId = _selectedLotId;

    final request = ++_priceRequest;

    setState(() {
      _monthlyPrice = null;
      _priceError = null;

      _loadingPrice =
          vehicleId != null &&
          lotId != null;
    });

    if (vehicleId == null || lotId == null) {
      return;
    }

    try {
      final price =
          await _service.getMonthlyTicketPrice(
        vehicleId: vehicleId,
        lotId: lotId,
      );

      if (!mounted ||
          request != _priceRequest) {
        return;
      }

      setState(() {
        _monthlyPrice = price;
        _loadingPrice = false;
      });
    } catch (e) {
      if (!mounted ||
          request != _priceRequest) {
        return;
      }

      setState(() {
        _monthlyPrice = null;
        _priceError = _message(e);
        _loadingPrice = false;
      });
    }
  }

  // =========================================
  // ĐĂNG KÝ VÉ THÁNG
  // =========================================

  Future<void> _register() async {
    if (_submitting || _loadingPrice) return;

    final vehicleId = _selectedVehicleId;
    final lotId = _selectedLotId;

    if (vehicleId == null) {
      _showMessage('Vui lòng chọn xe');
      return;
    }

    if (lotId == null) {
      _showMessage('Vui lòng chọn bãi xe');
      return;
    }

    if (_monthlyPrice == null) {
      _showMessage('Chưa lấy được giá vé tháng');
      return;
    }

    setState(() => _submitting = true);

    try {
      final result =
          await _service.createMonthlyTicket(
        vehicleId: vehicleId,
        lotId: lotId,
        months: _months,
      );

      if (!mounted) return;

      await _loadData();

      if (!mounted) return;

      _showResult(
        'Đăng ký vé tháng thành công',
        result,
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(_message(e));
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  // =========================================
  // GIA HẠN VÉ THÁNG
  // =========================================

  Future<void> _renew(
    Map<String, dynamic> ticket,
  ) async {
    if (_submitting) return;

    final id = _asInt(ticket['id']);

    if (id == null) {
      _showMessage('Mã vé không hợp lệ');
      return;
    }

    int months = 1;
    num? price;
    String? error;

    bool loading = true;
    bool sending = false;
    bool priceRequested = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, update) {
            Future<void> loadPrice() async {
              final vehicleId =
                  _asInt(ticket['xe_id']);

              final lotId =
                  _asInt(ticket['bai_xe_id']);

              if (vehicleId == null ||
                  lotId == null) {
                if (!dialogContext.mounted) {
                  return;
                }

                update(() {
                  loading = false;
                  error =
                      'Thiếu thông tin xe hoặc bãi';
                });

                return;
              }

              try {
                final result = await _service
                    .getMonthlyTicketPrice(
                  vehicleId: vehicleId,
                  lotId: lotId,
                );

                if (!dialogContext.mounted) {
                  return;
                }

                update(() {
                  price = result;
                  loading = false;
                });
              } catch (e) {
                if (!dialogContext.mounted) {
                  return;
                }

                update(() {
                  error = _message(e);
                  loading = false;
                });
              }
            }

            if (!priceRequested) {
              priceRequested = true;

              Future.microtask(loadPrice);
            }

            return AlertDialog(
              title: const Text(
                'Gia hạn vé tháng',
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: months,
                    decoration:
                        const InputDecoration(
                      labelText:
                          'Số tháng gia hạn',
                    ),
                    items: List.generate(
                      12,
                      (index) {
                        final value = index + 1;

                        return DropdownMenuItem<int>(
                          value: value,
                          child: Text('$value tháng'),
                        );
                      },
                    ),
                    onChanged: sending
                        ? null
                        : (value) {
                            if (value == null) return;

                            update(
                              () => months = value,
                            );
                          },
                  ),

                  const SizedBox(height: 16),

                  if (loading)
                    const Center(
                      child:
                          CircularProgressIndicator(),
                    )
                  else if (error != null)
                    Text(
                      error!,
                      style: const TextStyle(
                        color: Colors.red,
                      ),
                    )
                  else if (price != null) ...[
                    Text(
                      'Đơn giá: '
                      '${_money(price)}/tháng',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tổng tiền: '
                      '${_money(price! * months)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: sending
                      ? null
                      : () => Navigator.pop(
                            dialogContext,
                          ),
                  child: const Text('Đóng'),
                ),
                ElevatedButton(
                  onPressed: loading ||
                          error != null ||
                          price == null ||
                          sending
                      ? null
                      : () async {
                          if (sending) return;

                          update(() => sending = true);

                          try {
                            final result =
                                await _service
                                    .renewMonthlyTicket(
                              ticketId: id,
                              months: months,
                            );

                            if (!dialogContext.mounted) {
                              return;
                            }

                            Navigator.pop(
                              dialogContext,
                            );

                            await _loadData();

                            if (!mounted) return;

                            _showResult(
                              'Gia hạn thành công',
                              result,
                            );
                          } catch (e) {
                            if (!dialogContext.mounted) {
                              return;
                            }

                            update(() => sending = false);

                            _showMessage(_message(e));
                          }
                        },
                  child: sending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child:
                              CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Gia hạn'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // =========================================
  // HỦY VÉ THÁNG
  // =========================================

  Future<void> _cancel(
    Map<String, dynamic> ticket,
  ) async {
    if (_submitting) return;

    final id = _asInt(ticket['id']);

    if (id == null) {
      _showMessage('Mã vé không hợp lệ');
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hủy vé tháng'),
        content: const Text(
          'Bạn có chắc chắn muốn hủy '
          'vé tháng này không?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context, false),
            child: const Text('Không'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(context, true),
            child: const Text('Hủy vé'),
          ),
        ],
      ),
    );

    if (confirm != true ||
        !mounted ||
        _submitting) {
      return;
    }

    setState(() => _submitting = true);

    try {
      await _service.cancelMonthlyTicket(
        ticketId: id,
      );

      if (!mounted) return;

      await _loadData();

      if (!mounted) return;

      _showMessage('Hủy vé tháng thành công');
    } catch (e) {
      if (!mounted) return;

      _showMessage(_message(e));
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  // =========================================
  // HIỂN THỊ KẾT QUẢ
  // =========================================

  void _showResult(
    String title,
    Map<String, dynamic> result,
  ) {
    final raw = result['ve'] ?? result;

    final ve = raw is Map
        ? Map<String, dynamic>.from(raw)
        : result;

    final total =
        ve['tong_tien'] ?? ve['gia'];

    final months = ve['so_thang'];

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            if (months != null)
              Text('Thời hạn: $months tháng'),

            const SizedBox(height: 8),

            Text(
              'Tổng tiền: ${_money(total)}',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  String _vehicleName(Vehicle vehicle) {
    return vehicle.plate;
  }

  String _lotName(ParkingLot lot) {
    return lot.name;
  }

  // =========================================
  // FORM ĐĂNG KÝ
  // =========================================

  Widget _buildRegistration() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            const Text(
              'Đăng ký vé tháng',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 16),

            // CHỌN XE
            DropdownButtonFormField<int>(
              key: ValueKey(
                'vehicle_$_selectedVehicleId',
              ),
              initialValue: _selectedVehicleId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Chọn xe',
                border: OutlineInputBorder(),
              ),
              items: _vehicles.map((vehicle) {
                return DropdownMenuItem<int>(
                  value: vehicle.id,
                  child: Text(
                    _vehicleName(vehicle),
                  ),
                );
              }).toList(),
              onChanged: _submitting
                  ? null
                  : (value) {
                      setState(() {
                        _selectedVehicleId = value;
                      });

                      _loadPrice();
                    },
            ),

            const SizedBox(height: 12),

            // CHỌN BÃI XE
            DropdownButtonFormField<int>(
              key: ValueKey(
                'lot_$_selectedLotId',
              ),
              initialValue: _selectedLotId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Chọn bãi xe',
                border: OutlineInputBorder(),
              ),
              items: _lots.map((lot) {
                return DropdownMenuItem<int>(
                  value: lot.id,
                  child: Text(
                    _lotName(lot),
                  ),
                );
              }).toList(),
              onChanged: _submitting
                  ? null
                  : (value) {
                      setState(() {
                        _selectedLotId = value;
                      });

                      _loadPrice();
                    },
            ),

            const SizedBox(height: 12),

            // CHỌN THỜI HẠN
            DropdownButtonFormField<int>(
              key: ValueKey(
                'months_$_months',
              ),
              initialValue: _months,
              decoration: const InputDecoration(
                labelText: 'Thời hạn vé',
                border: OutlineInputBorder(),
              ),
              items: List.generate(
                12,
                (index) {
                  final value = index + 1;

                  return DropdownMenuItem<int>(
                    value: value,
                    child: Text('$value tháng'),
                  );
                },
              ),
              onChanged: _submitting
                  ? null
                  : (value) {
                      if (value == null) return;

                      setState(() {
                        _months = value;
                      });
                    },
            ),

            const SizedBox(height: 16),

            // TỔNG TIỀN
            if (_loadingPrice)
              const Center(
                child: CircularProgressIndicator(),
              )
            else if (_priceError != null)
              Text(
                _priceError!,
                style: const TextStyle(
                  color: Colors.red,
                ),
              )
            else if (_monthlyPrice != null) ...[
              Row(
                children: [
                  const Text('Đơn giá:'),
                  const Spacer(),
                  Text(
                    '${_money(_monthlyPrice)}/tháng',
                  ),
                ],
              ),

              const SizedBox(height: 8),

              Row(
                children: [
                  const Text(
                    'Tổng tiền:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _money(_totalPrice),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
                ],
              ),
            ] else
              const Text(
                'Chọn xe và bãi để xem tổng tiền',
              ),

            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submitting ||
                        _loadingPrice ||
                        _monthlyPrice == null
                    ? null
                    : _register,
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child:
                            CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Đăng ký vé tháng'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================
  // HIỂN THỊ VÉ THÁNG
  // =========================================

  Widget _buildTicket(
    Map<String, dynamic> ticket,
  ) {
    final status =
        ticket['trang_thai']?.toString() ?? '';

    final active = status == 'hieu_luc';

    return Card(
      child: ListTile(
        isThreeLine: true,
        title: Text(
          '${ticket['bien_so'] ?? 'Xe'} - '
          '${ticket['ten_bai'] ?? 'Bãi xe'}',
        ),
        subtitle: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Text(
              'Từ ${ticket['ngay_bat_dau']} '
              'đến ${ticket['ngay_het_han']}',
            ),
            Text(
              'Giá: ${_money(ticket['gia'])}',
            ),
            Text(
              'Trạng thái: $status',
            ),
            Text(
              'Còn lại: '
              '${ticket['so_ngay_con_lai'] ?? 0} '
              'ngày',
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          enabled: !_submitting,
          onSelected: (value) {
            if (value == 'renew') {
              _renew(ticket);
            } else if (value == 'cancel') {
              _cancel(ticket);
            }
          },
          itemBuilder: (context) => [
            if (status != 'da_huy')
              const PopupMenuItem(
                value: 'renew',
                child: Text('Gia hạn'),
              ),
            if (active)
              const PopupMenuItem(
                value: 'cancel',
                child: Text('Hủy vé'),
              ),
          ],
        ),
      ),
    );
  }

  // =========================================
  // GIAO DIỆN CHÍNH
  // =========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vé tháng'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: [
                      Text(_error!),

                      const SizedBox(height: 12),

                      ElevatedButton(
                        onPressed: _loadData,
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadData,
                  child: ListView(
                    physics:
                        const AlwaysScrollableScrollPhysics(),
                    padding:
                        const EdgeInsets.all(16),
                    children: [
                      _buildRegistration(),

                      const SizedBox(height: 16),

                      const Text(
                        'Vé tháng của tôi',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      if (_tickets.isEmpty)
                        const Center(
                          child: Text('Chưa có vé tháng'),
                        )
                      else
                        ..._tickets.map(_buildTicket),
                    ],
                  ),
                ),
    );
  }
}