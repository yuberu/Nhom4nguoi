
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/vehicle.dart';
import '../services/parking_service.dart';
import '../widgets/list_state_view.dart';
import '../widgets/snack.dart';
import 'vehicle_form_screen.dart';

class VehiclesTab extends StatefulWidget {
  const VehiclesTab({super.key});

  @override
  State<VehiclesTab> createState() => _VehiclesTabState();
}

class _VehiclesTabState extends State<VehiclesTab> {
  final _service = ParkingService();
  final _searchController = TextEditingController();

  List<Vehicle> _vehicles = [];
  bool _loading = true;
  String? _error;
  String _keyword = '';

  @override
  void initState() {
    super.initState();
    _load();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _keyword = _searchController.text.trim().toLowerCase();
    });
  }

  List<Vehicle> get _filteredVehicles {
    if (_keyword.isEmpty) return _vehicles;

    return _vehicles.where((vehicle) {
      final text = [
        vehicle.plate,
        vehicle.typeLabel,
        vehicle.brand,
        vehicle.color ?? '',
      ].join(' ').toLowerCase();

      return text.contains(_keyword);
    }).toList();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final data = await _service.getVehicles();

      if (!mounted) return;

      setState(() {
        _vehicles = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() => _error = e.message);

      if (_vehicles.isNotEmpty) {
        showSnack(context, e.message);
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Không thể tải danh sách phương tiện.';
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  // =========================================
  // THÊM / CHỈNH SỬA XE
  // =========================================

  Future<void> _openForm([Vehicle? vehicle]) async {
    final saved = await Navigator.push<Vehicle>(
      context,
      MaterialPageRoute(
        builder: (_) => VehicleFormScreen(vehicle: vehicle),
      ),
    );

    if (!mounted || saved == null) return;

    setState(() {
      if (vehicle == null) {
        _vehicles.insert(0, saved);
      } else {
        final index = _vehicles.indexWhere(
          (v) => v.id == vehicle.id,
        );

        if (index >= 0) {
          _vehicles[index] = saved;
        }
      }
    });

    showSnack(
      context,
      vehicle == null
          ? 'Đã thêm xe ${saved.plate}'
          : 'Đã cập nhật xe ${saved.plate}',
    );
  }

  // =========================================
  // XÓA XE VÀ HOÀN TÁC
  // =========================================

  Future<void> _deleteWithUndo(
    int index,
    Vehicle vehicle,
  ) async {
    if (!mounted) return;

    setState(() {
      _vehicles.removeWhere((v) => v.id == vehicle.id);
    });

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    final controller = messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF303044),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        content: Text(
          'Đã xóa xe ${vehicle.plate}',
        ),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Hoàn tác',
          textColor: Colors.white,
          onPressed: () {
            if (!mounted) return;

            setState(() {
              _vehicles.insert(
                math.min(index, _vehicles.length),
                vehicle,
              );
            });
          },
        ),
      ),
    );

    final reason = await controller.closed;

    if (reason == SnackBarClosedReason.action) {
      return;
    }

    try {
      await _service.deleteVehicle(vehicle.id);
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _vehicles.insert(
          math.min(index, _vehicles.length),
          vehicle,
        );
      });

      showSnack(
        context,
        'Xóa thất bại: ${e.message}',
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _vehicles.insert(
          math.min(index, _vehicles.length),
          vehicle,
        );
      });

      showSnack(
        context,
        'Không thể xóa xe. Vui lòng thử lại.',
      );
    }
  }

  Future<void> _confirmDelete(
    Vehicle vehicle,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Xóa phương tiện?'),
          content: Text(
            'Bạn có chắc muốn xóa xe ${vehicle.plate} không?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Xóa xe'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final index = _vehicles.indexWhere(
      (v) => v.id == vehicle.id,
    );

    if (index >= 0) {
      await _deleteWithUndo(index, vehicle);
    }
  }

  // =========================================
  // GIAO DIỆN
  // =========================================

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,

      appBar: AppBar(
        elevation: 0,
        titleSpacing: 20,
        title: const Text(
          'Garage của tôi',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 21,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            onPressed: () => _load(silent: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        elevation: 3,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Thêm xe',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),

      body: ListStateView(
        loading: _loading,
        error: _error,
        isEmpty: _vehicles.isEmpty,
        emptyText: 'Bạn chưa có phương tiện nào.\nHãy thêm xe để bắt đầu đặt chỗ.',
        emptyIcon: Icons.garage_outlined,
        onRefresh: () => _load(silent: true),

        child: RefreshIndicator(
          onRefresh: () => _load(silent: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
            children: [
              _buildOverview(cs),

              const SizedBox(height: 24),

              _buildSearch(cs),

              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Danh sách phương tiện',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${_filteredVehicles.length} xe',
                    style: TextStyle(
                      color: cs.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              if (_filteredVehicles.isEmpty)
                _buildNoSearchResult(cs)
              else
                ..._filteredVehicles.map(
                  (vehicle) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildVehicleCard(
                      vehicle,
                      cs,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================
  // THẺ TỔNG QUAN
  // =========================================

  Widget _buildOverview(ColorScheme cs) {
    final carCount = _vehicles.where(
      (v) => v.type == Vehicle.car,
    ).length;

    final motorCount = _vehicles.length - carCount;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            cs.primary,
            Color.lerp(cs.primary, const Color(0xFF9B8CF5), 0.55)!,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: cs.primary.withValues(alpha: 0.20),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.garage_rounded,
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.directions_car_filled_rounded,
                color: Colors.white70,
                size: 35,
              ),
            ],
          ),

          const SizedBox(height: 18),

          const Text(
            'Tổng phương tiện',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            '${_vehicles.length}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              _overviewItem(
                Icons.two_wheeler_rounded,
                '$motorCount xe máy',
              ),
              const SizedBox(width: 18),
              _overviewItem(
                Icons.directions_car_rounded,
                '$carCount ô tô',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _overviewItem(IconData icon, String text) {
    return Row(
      children: [
        Icon(
          icon,
          color: Colors.white70,
          size: 17,
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // =========================================
  // TÌM KIẾM
  // =========================================

  Widget _buildSearch(ColorScheme cs) {
    return TextField(
      controller: _searchController,
      decoration: InputDecoration(
        hintText: 'Tìm theo biển số, hãng xe...',
        prefixIcon: Icon(
          Icons.search_rounded,
          color: cs.primary,
        ),
        suffixIcon: _keyword.isNotEmpty
            ? IconButton(
                tooltip: 'Xóa tìm kiếm',
                onPressed: _searchController.clear,
                icon: const Icon(Icons.close_rounded),
              )
            : null,
        filled: true,
        fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: cs.primary,
            width: 1.5,
          ),
        ),
      ),
    );
  }

  // =========================================
  // THẺ PHƯƠNG TIỆN
  // =========================================

  Widget _buildVehicleCard(
    Vehicle vehicle,
    ColorScheme cs,
  ) {
    final isCar = vehicle.type == Vehicle.car;

    final detail = [
      vehicle.typeLabel,
      vehicle.brand,
      if (vehicle.color != null && vehicle.color!.isNotEmpty)
        vehicle.color!,
    ].where((e) => e.isNotEmpty).join(' · ');

    final icon = isCar
        ? Icons.directions_car_filled_rounded
        : Icons.two_wheeler_rounded;

    final iconBackground = isCar
        ? const Color(0xFFE4EAFE)
        : const Color(0xFFEAE7FF);

    final iconColor = isCar
        ? const Color(0xFF4772C8)
        : const Color(0xFF7161C8);

    return Dismissible(
      key: ValueKey(vehicle.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: cs.errorContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Icon(
          Icons.delete_outline_rounded,
          color: cs.onErrorContainer,
          size: 28,
        ),
      ),
      onDismissed: (_) {
        final index = _vehicles.indexWhere(
          (v) => v.id == vehicle.id,
        );

        _deleteWithUndo(
          index < 0 ? 0 : index,
          vehicle,
        );
      },
      child: Material(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openForm(vehicle),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.45),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.025),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 29,
                  ),
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vehicle.plate,
                        style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        detail.isEmpty ? 'Chưa có thông tin' : detail,
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 8),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isCar ? 'Ô tô' : 'Xe máy',
                          style: TextStyle(
                            color: cs.onPrimaryContainer,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                PopupMenuButton<String>(
                  tooltip: 'Tùy chọn',
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: cs.onSurfaceVariant,
                  ),
                  onSelected: (value) {
                    if (value == 'edit') {
                      _openForm(vehicle);
                    } else if (value == 'delete') {
                      _confirmDelete(vehicle);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 20),
                          SizedBox(width: 10),
                          Text('Chỉnh sửa'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            color: cs.error,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Xóa phương tiện',
                            style: TextStyle(color: cs.error),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =========================================
  // KHÔNG TÌM THẤY KẾT QUẢ
  // =========================================

  Widget _buildNoSearchResult(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Column(
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 48,
            color: cs.onSurfaceVariant.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          const Text(
            'Không tìm thấy phương tiện',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Thử tìm bằng biển số hoặc tên hãng xe.',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
