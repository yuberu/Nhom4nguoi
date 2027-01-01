
import 'package:flutter/material.dart';

import '../core/api_client.dart';

class ThongKeScreen extends StatefulWidget {
  const ThongKeScreen({super.key});

  @override
  State<ThongKeScreen> createState() => _ThongKeScreenState();
}

class _ThongKeScreenState extends State<ThongKeScreen> {
  bool _loading = true;
  String? _error;

  int _tongLuotGui = 0;
  num _tongTien = 0;
  int _veHieuLuc = 0;
  int _veHetHan = 0;

  List<Map<String, dynamic>> _bieuDo = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response =
          await ApiClient.instance.get('/thong-ke');

      if (response is! Map) {
        throw ApiException('Dữ liệu thống kê không hợp lệ.');
      }

      final data = response['data'];

      if (response['thanhCong'] != true || data is! Map) {
        throw ApiException(
          response['thongBao']?.toString() ??
              'Không thể tải thống kê.',
        );
      }

      final veThang = data['ve_thang'] is Map
          ? data['ve_thang'] as Map
          : <dynamic, dynamic>{};

      final rawBieuDo = data['bieu_do_luot_gui'];

      final bieuDo = rawBieuDo is List
          ? rawBieuDo
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : <Map<String, dynamic>>[];

      if (!mounted) return;

      setState(() {
        _tongLuotGui =
            int.tryParse('${data['tong_luot_gui'] ?? 0}') ?? 0;

        _tongTien =
            num.tryParse('${data['tong_tien_da_chi'] ?? 0}') ?? 0;

        _veHieuLuc =
            int.tryParse('${veThang['dang_hieu_luc'] ?? 0}') ?? 0;

        _veHetHan =
            int.tryParse('${veThang['da_het_han'] ?? 0}') ?? 0;

        _bieuDo = bieuDo;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Không thể tải thống kê. Vui lòng thử lại.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  String _formatMoney(num value) {
    final amount = value.round().toString();
    final buffer = StringBuffer();

    for (int i = 0; i < amount.length; i++) {
      if (i > 0 && (amount.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(amount[i]);
    }

    return '${buffer.toString()} đ';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        title: const Text(
          'Thống kê hoạt động',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(
                    height: 400,
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ],
              )
            : _error != null
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 100),
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 55,
                        color: cs.onSurfaceVariant,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: FilledButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Thử lại'),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                    children: [
                      Text(
                        'Tổng quan hoạt động',
                        style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Thống kê các hoạt động gửi xe của bạn',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 18),

                      Row(
                        children: [
                          Expanded(
                            child: _statCard(
                              title: 'Tổng lượt gửi',
                              value: '$_tongLuotGui',
                              unit: 'lượt',
                              icon: Icons.local_parking_rounded,
                              color: cs.primary,
                              cs: cs,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _statCard(
                              title: 'Tổng đã chi',
                              value: _formatMoney(_tongTien),
                              unit: '',
                              icon: Icons.payments_outlined,
                              color: const Color(0xFF16865B),
                              cs: cs,
                              compact: true,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      _sectionTitle('Lượt gửi xe theo tháng', cs),
                      const SizedBox(height: 12),
                      _buildChart(cs),

                      const SizedBox(height: 24),

                      _sectionTitle('Tình trạng vé tháng', cs),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: _ticketCard(
                              title: 'Đang hiệu lực',
                              count: _veHieuLuc,
                              icon: Icons.verified_rounded,
                              color: const Color(0xFF16865B),
                              cs: cs,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ticketCard(
                              title: 'Đã hết hạn',
                              count: _veHetHan,
                              icon: Icons.event_busy_rounded,
                              color: const Color(0xFFD18A28),
                              cs: cs,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _sectionTitle(String title, ColorScheme cs) {
    return Text(
      title,
      style: TextStyle(
        color: cs.onSurface,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _statCard({
    required String title,
    required String value,
    required String unit,
    required IconData icon,
    required Color color,
    required ColorScheme cs,
    bool compact = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 25),
          const SizedBox(height: 14),
          Text(
            title,
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            value,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: compact ? 16 : 27,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (unit.isNotEmpty)
            Text(
              unit,
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChart(ColorScheme cs) {
    final maxValue = _bieuDo.fold<int>(
      0,
      (max, item) {
        final value =
            int.tryParse('${item['so_luot_gui'] ?? 0}') ?? 0;
        return value > max ? value : max;
      },
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: _bieuDo.isEmpty
          ? const SizedBox(
              height: 150,
              child: Center(child: Text('Chưa có dữ liệu')),
            )
          : Column(
              children: [
                SizedBox(
                  height: 175,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: _bieuDo.map((item) {
                      final count =
                          int.tryParse('${item['so_luot_gui'] ?? 0}') ?? 0;

                      final ratio = maxValue == 0
                          ? 0.0
                          : count / maxValue;

                      final height = count == 0
                          ? 3.0
                          : 12.0 + ratio * 105;

                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                '$count',
                                style: TextStyle(
                                  color: cs.onSurface,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                height: height,
                                decoration: BoxDecoration(
                                  color: cs.primary,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(7),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${item['thang'] ?? ''}',
                                style: TextStyle(
                                  color: cs.onSurfaceVariant,
                                  fontSize: 9,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Số lượt gửi xe trong từng tháng',
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _ticketCard({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    required ColorScheme cs,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 25),
          const SizedBox(height: 13),
          Text(
            title,
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '$count vé',
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
