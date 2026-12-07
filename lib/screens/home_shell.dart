
import 'package:flutter/material.dart';

import 'lots_tab.dart';
import 'profile_tab.dart';
import 'vehicles_tab.dart';

/// Màn hình chính dành cho khách hàng.
///
/// Gồm 3 tab:
/// 1. Bãi xe
/// 2. Xe của tôi
/// 3. Tài khoản
///
/// IndexedStack giữ trạng thái các tab khi chuyển đổi.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  /// Danh sách các màn hình của khách hàng.
  static const List<Widget> _pages = [
    LotsTab(),
    VehiclesTab(),
    ProfileTab(),
  ];

  /// Danh sách các mục điều hướng.
  static const List<NavigationDestination> _destinations = [
    NavigationDestination(
      icon: Icon(Icons.local_parking_outlined),
      selectedIcon: Icon(Icons.local_parking),
      label: 'Bãi xe',
    ),
    NavigationDestination(
      icon: Icon(Icons.directions_car_outlined),
      selectedIcon: Icon(Icons.directions_car),
      label: 'Xe của tôi',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Tài khoản',
    ),
  ];

  /// Chuyển tab.
  void _onDestinationSelected(int index) {
    if (index == _currentIndex) return;

    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _currentIndex,
          children: _pages,
        ),
      ),

      // Thanh điều hướng phía dưới.
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: _destinations,
        labelBehavior:
            NavigationDestinationLabelBehavior.alwaysShow,
      ),
    );
  }
}
