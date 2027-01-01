import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../models/app_user.dart';
import '../services/parking_service.dart';

import 'booking_history_screen.dart';
import 'thong_ke_screen.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _service = ParkingService();

  AppUser? _user;
  String? _error;
  bool _loading = true;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // =========================================
  // TẢI THÔNG TIN TÀI KHOẢN
  // =========================================

  Future<void> _load() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = await _service.me();

      if (!mounted) return;

      setState(() {
        _user = user;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Không thể tải thông tin tài khoản.';
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  // =========================================
  // CHỮ ĐẠI DIỆN
  // =========================================

  String _getInitial(String? name) {
    final value = name?.trim() ?? '';

    if (value.isEmpty) return '?';

    return String.fromCharCode(value.runes.first).toUpperCase();
  }

  // =========================================
  // ĐĂNG XUẤT
  // =========================================

  Future<void> _logout() async {
    if (_loggingOut) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: const Icon(
            Icons.logout_rounded,
            color: Color(0xFFD84B4B),
            size: 32,
          ),
          title: const Text(
            'Đăng xuất',
            textAlign: TextAlign.center,
          ),
          content: const Text(
            'Bạn có chắc chắn muốn đăng xuất khỏi tài khoản không?',
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Ở lại'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD84B4B),
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Đăng xuất'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _loggingOut = true);

    try {
      await _service.logout();

      if (!mounted) return;

      Navigator.of(context).pushNamedAndRemoveUntil(
        '/login',
        (route) => false,
      );
    } catch (_) {
      if (!mounted) return;

      setState(() => _loggingOut = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể đăng xuất. Vui lòng thử lại.'),
        ),
      );
    }
  }

  // =========================================
  // GIAO DIỆN CHÍNH
  // =========================================

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,

      appBar: AppBar(
        title: const Text(
          'Tài khoản',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w700,
          ),
        ),
        titleSpacing: 20,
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
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            if (_loading && _user == null)
              const SizedBox(
                height: 280,
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null && _user == null)
              _buildError(cs)
            else if (_user != null) ...[
              _buildProfileCard(cs),

              const SizedBox(height: 24),

              _buildSectionTitle(
                'Tài khoản của bạn',
                'Quản lý thông tin và hoạt động',
                cs,
              ),

              const SizedBox(height: 12),

              _buildInformationCard(cs),

              const SizedBox(height: 24),

              _buildSectionTitle(
                'Quản lý đặt chỗ',
                'Theo dõi các hoạt động gửi xe',
                cs,
              ),

              const SizedBox(height: 12),

              _buildBookingCard(cs),

const SizedBox(height: 24),

_buildSectionTitle(
  'Thống kê hoạt động',
  'Theo dõi tình hình gửi xe của bạn',
  cs,
),

const SizedBox(height: 12),

_buildStatisticsCard(cs),

const SizedBox(height: 24),

_buildLogoutButton(cs),

const SizedBox(height: 20),

              const SizedBox(height: 20),

              Center(
                child: Text(
                  'PARKING CLIENT',
                  style: TextStyle(
                    color: cs.onSurfaceVariant.withValues(alpha: 0.55),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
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
  // HỒ SƠ CÁ NHÂN
  // =========================================

  Widget _buildProfileCard(ColorScheme cs) {
    final user = _user!;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            cs.primary,
            Color.lerp(
              cs.primary,
              const Color(0xFF9B8CF5),
              0.55,
            )!,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: cs.primary.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.20),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.65),
                width: 2,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              _getInitial(user.fullName),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 35,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          const SizedBox(height: 16),

          Text(
            user.fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            user.email,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),

          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.17),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: Colors.white,
                  size: 15,
                ),
                SizedBox(width: 6),
                Text(
                  'Tài khoản khách hàng',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================
  // TIÊU ĐỀ CÁC NHÓM
  // =========================================

  Widget _buildSectionTitle(
    String title,
    String subtitle,
    ColorScheme cs,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: cs.onSurface,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            color: cs.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  // =========================================
  // THÔNG TIN TÀI KHOẢN
  // =========================================

  Widget _buildInformationCard(ColorScheme cs) {
    final user = _user!;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        children: [
          _informationTile(
            icon: Icons.person_outline_rounded,
            title: 'Họ và tên',
            value: user.fullName,
            cs: cs,
          ),

          Divider(
            height: 1,
            indent: 56,
            color: cs.outlineVariant.withValues(alpha: 0.5),
          ),

          _informationTile(
            icon: Icons.email_outlined,
            title: 'Email',
            value: user.email,
            cs: cs,
          ),

          if (user.phone != null && user.phone!.isNotEmpty) ...[
            Divider(
              height: 1,
              indent: 56,
              color: cs.outlineVariant.withValues(alpha: 0.5),
            ),

            _informationTile(
              icon: Icons.phone_outlined,
              title: 'Số điện thoại',
              value: user.phone!,
              cs: cs,
            ),
          ],
        ],
      ),
    );
  }

  Widget _informationTile({
    required IconData icon,
    required String title,
    required String value,
    required ColorScheme cs,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 14,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: cs.primary,
              size: 19,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================
  // LỊCH SỬ ĐẶT CHỖ
  // =========================================

  Widget _buildBookingCard(ColorScheme cs) {
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const BookingHistoryScreen(),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  Icons.history_rounded,
                  color: cs.primary,
                  size: 25,
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lịch sử đặt chỗ',
                      style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Xem các lượt gửi xe của bạn',
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
  // =========================================
// THỐNG KÊ HOẠT ĐỘNG
// =========================================

Widget _buildStatisticsCard(ColorScheme cs) {
  return Material(
    color: cs.surface,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const ThongKeScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                Icons.bar_chart_rounded,
                color: cs.primary,
                size: 25,
              ),
            ),

            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Thống kê của tôi',
                    style: TextStyle(
                      color: cs.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Lượt gửi xe, chi phí và vé tháng',
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),

            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 16,
              color: cs.onSurfaceVariant,
            ),
          ],
        ),
      ),
    ),
  );
}

  // =========================================
  // ĐĂNG XUẤT
  // =========================================

  Widget _buildLogoutButton(ColorScheme cs) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: OutlinedButton.icon(
        onPressed: _loggingOut ? null : _logout,
        icon: _loggingOut
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              )
            : const Icon(Icons.logout_rounded),
        label: Text(
          _loggingOut ? 'Đang đăng xuất...' : 'Đăng xuất tài khoản',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: cs.error,
          side: BorderSide(
            color: cs.error.withValues(alpha: 0.4),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  // =========================================
  // LỖI TẢI THÔNG TIN
  // =========================================

  Widget _buildError(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 70),
      child: Column(
        children: [
          Icon(
            Icons.cloud_off_outlined,
            size: 55,
            color: cs.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            'Không thể tải thông tin tài khoản',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: cs.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error ?? 'Vui lòng thử lại.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }
}
