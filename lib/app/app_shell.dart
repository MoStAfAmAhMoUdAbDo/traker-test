import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/auth_controller.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/history/history_screen.dart';
import '../features/map/live_map_screen.dart';
import '../features/map/team_positions_api.dart';
import '../features/settings/settings_screen.dart';
import '../tracking/location_repository.dart';
import '../tracking/location_tracking_manager.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.tracking,
    this.auth,
    this.teamPositionsApi,
    this.historyRepository,
  });

  final LocationTrackingManager? tracking;
  final AuthController? auth;
  final TeamPositionsApi? teamPositionsApi;
  final LocationRepository? historyRepository;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  late final LocationTrackingManager _tracking;
  late final AuthController _auth;
  bool _wasManager = false;

  @override
  void initState() {
    super.initState();
    _tracking = widget.tracking ?? LocationTrackingManager.instance;
    _auth = widget.auth ?? AuthController.instance;
    _wasManager = _auth.isManager;
    _auth.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (_wasManager != _auth.isManager) {
      _wasManager = _auth.isManager;
      _index = 0;
    }
    if (mounted) {
      setState(() {});
    }
  }

  int get _mapIndex => 1;

  int get _settingsIndex => _auth.isManager ? 3 : 2;

  void _selectIndex(int index) {
    setState(() => _index = index);
  }

  Future<void> _logout() async {
    await _tracking.stop();
    await _auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final isManager = _auth.isManager;
    final pages = <Widget>[
      DashboardScreen(
        tracking: _tracking,
        auth: _auth,
        onOpenMap: isManager ? () => _selectIndex(_mapIndex) : null,
        onOpenSettings: () => _selectIndex(_settingsIndex),
      ),
      if (isManager)
        LiveMapScreen(
          auth: _auth,
          teamPositionsApi: widget.teamPositionsApi,
          isActive: _index == _mapIndex,
          onUnauthorized: () => _selectIndex(0),
        ),
      HistoryScreen(tracking: _tracking, repository: widget.historyRepository),
      SettingsScreen(tracking: _tracking, auth: _auth, onLoggedOut: _logout),
    ];

    final safeIndex = _index.clamp(0, pages.length - 1);

    return WithForegroundTask(
      child: Scaffold(
        body: IndexedStack(index: safeIndex, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: safeIndex,
          onDestinationSelected: _selectIndex,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            if (isManager)
              const NavigationDestination(
                icon: Icon(Icons.map_outlined),
                selectedIcon: Icon(Icons.map),
                label: 'Live Map',
              ),
            const NavigationDestination(
              icon: Icon(Icons.history_outlined),
              selectedIcon: Icon(Icons.history),
              label: 'History',
            ),
            const NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}
