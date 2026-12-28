import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters/app_date_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../auth/auth_controller.dart';
import 'team_position.dart';
import 'team_positions_api.dart';

class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({
    super.key,
    required this.auth,
    this.teamPositionsApi,
    this.isActive = true,
    this.onUnauthorized,
  });

  final AuthController auth;
  final TeamPositionsApi? teamPositionsApi;
  final bool isActive;
  final VoidCallback? onUnauthorized;

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen>
    with WidgetsBindingObserver {
  static const _refreshInterval = Duration(seconds: 20);

  final MapController _mapController = MapController();
  late final TeamPositionsApi _api;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _refreshTimer;
  bool _offline = false;
  bool _loading = false;
  String? _error;
  List<TeamPosition> _positions = const [];
  String? _selectedUserId;
  int _requestId = 0;
  bool _inBackground = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _api = widget.teamPositionsApi ?? TeamPositionsApi();
    widget.auth.addListener(_onAuthChanged);
    try {
      _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
        _onConnectivityChanged,
      );
    } catch (_) {
      // Tests and platforms without connectivity still show the map.
    }
    _loadConnectivity();
    _syncRefresh();
  }

  @override
  void didUpdateWidget(covariant LiveMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      oldWidget.auth.removeListener(_onAuthChanged);
      widget.auth.addListener(_onAuthChanged);
    }
    if (oldWidget.isActive != widget.isActive ||
        oldWidget.auth != widget.auth) {
      _syncRefresh();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final inBackground =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    if (state == AppLifecycleState.inactive || inBackground == _inBackground) {
      return;
    }
    _inBackground = inBackground;
    _syncRefresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.auth.removeListener(_onAuthChanged);
    _refreshTimer?.cancel();
    _connectivitySubscription?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    if (!widget.auth.isManager) {
      _refreshTimer?.cancel();
      widget.onUnauthorized?.call();
    }
    _syncRefresh();
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadConnectivity() async {
    try {
      final results = await Connectivity().checkConnectivity();
      _onConnectivityChanged(results);
    } catch (_) {
      // Tests and platforms without connectivity still show the map.
    }
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    final offline = results.contains(ConnectivityResult.none);
    if (mounted && offline != _offline) {
      setState(() => _offline = offline);
    }
  }

  void _syncRefresh() {
    final shouldRefresh =
        widget.isActive && widget.auth.isManager && !_inBackground;
    if (!shouldRefresh) {
      _refreshTimer?.cancel();
      _refreshTimer = null;
      return;
    }
    _refreshTimer ??= Timer.periodic(_refreshInterval, (_) => _loadPositions());
    _loadPositions();
  }

  Future<void> _loadPositions() async {
    if (!widget.auth.isManager) {
      return;
    }
    final session = widget.auth.session;
    if (session == null) {
      return;
    }

    final requestId = ++_requestId;
    if (mounted && _positions.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final positions = await _api.fetch(
        token: session.token,
        companyId: session.companyId,
      );
      if (!mounted || requestId != _requestId) {
        return;
      }
      setState(() {
        _positions = positions;
        _loading = false;
        _error = null;
        if (_selectedUserId != null &&
            positions.every((item) => item.userId != _selectedUserId)) {
          _selectedUserId = null;
        }
      });
      _fitVisiblePositions();
    } on TeamPositionsException catch (error) {
      _showLoadError(requestId, error.message);
    } on DioException {
      _showLoadError(
        requestId,
        'Team locations could not be loaded. Check your connection and try again.',
      );
    } catch (_) {
      _showLoadError(
        requestId,
        'Team locations could not be loaded. Please try again.',
      );
    }
  }

  void _showLoadError(int requestId, String message) {
    if (!mounted || requestId != _requestId) {
      return;
    }
    setState(() {
      _loading = false;
      _error = message;
    });
  }

  List<TeamPosition> get _mappedPositions =>
      _positions.where((item) => item.hasCoordinates).toList();

  TeamPosition? get _selected {
    final selectedId = _selectedUserId;
    if (selectedId == null) {
      return null;
    }
    for (final item in _positions) {
      if (item.userId == selectedId) {
        return item;
      }
    }
    return null;
  }

  void _fitVisiblePositions() {
    final points = _mappedPositions
        .map((item) => LatLng(item.latitude!, item.longitude!))
        .toList();
    if (points.isEmpty) {
      return;
    }
    try {
      if (points.length == 1) {
        _mapController.move(points.first, 15);
        return;
      }
      _mapController.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.all(48),
        ),
      );
    } catch (_) {
      // The controller is unavailable until the map is first built.
    }
  }

  void _select(TeamPosition position) {
    setState(() => _selectedUserId = position.userId);
    if (!position.hasCoordinates) {
      return;
    }
    try {
      _mapController.move(LatLng(position.latitude!, position.longitude!), 16);
    } catch (_) {
      // The controller is unavailable until the map is first built.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.auth.isManager) {
      return Scaffold(
        appBar: AppBar(title: const Text('Team live map')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Team live map is available to managers only.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final mapped = _mappedPositions;
    final selected = _selected;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Team live map'),
        actions: [
          IconButton(
            tooltip: 'Refresh team locations',
            onPressed: _loading ? null : _loadPositions,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_offline)
            const Material(
              color: Color(0xFFFFF4E5),
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'You are offline. Team locations may be out of date.',
                  style: TextStyle(color: AppColors.warning),
                ),
              ),
            ),
          if (_error != null)
            Material(
              color: const Color(0xFFFFF4E5),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error),
                ),
              ),
            ),
          Expanded(
            child: _loading && _positions.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : mapped.isEmpty
                ? const _EmptyTeamMapState()
                : _TeamMapBody(
                    mapController: _mapController,
                    positions: mapped,
                    selectedUserId: _selectedUserId,
                    onSelect: _select,
                  ),
          ),
          _TeamMapDetails(
            positions: _positions,
            selected: selected,
            onSelect: _select,
          ),
        ],
      ),
    );
  }
}

class _TeamMapBody extends StatelessWidget {
  const _TeamMapBody({
    required this.mapController,
    required this.positions,
    required this.selectedUserId,
    required this.onSelect,
  });

  final MapController mapController;
  final List<TeamPosition> positions;
  final String? selectedUserId;
  final ValueChanged<TeamPosition> onSelect;

  @override
  Widget build(BuildContext context) {
    final first = positions.first;
    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: LatLng(first.latitude!, first.longitude!),
        initialZoom: 13,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.traking_bacground_app_test',
        ),
        MarkerLayer(
          markers: [
            for (final position in positions)
              Marker(
                point: LatLng(position.latitude!, position.longitude!),
                width: 44,
                height: 44,
                child: GestureDetector(
                  onTap: () => onSelect(position),
                  child: Icon(
                    Icons.location_on,
                    color: position.userId == selectedUserId
                        ? AppColors.blue
                        : AppColors.navy,
                    size: 40,
                  ),
                ),
              ),
          ],
        ),
        SimpleAttributionLayer.singleLink(text: 'OpenStreetMap contributors'),
      ],
    );
  }
}

class _EmptyTeamMapState extends StatelessWidget {
  const _EmptyTeamMapState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No team locations are available yet.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
      ),
    );
  }
}

class _TeamMapDetails extends StatelessWidget {
  const _TeamMapDetails({
    required this.positions,
    required this.selected,
    required this.onSelect,
  });

  final List<TeamPosition> positions;
  final TeamPosition? selected;
  final ValueChanged<TeamPosition> onSelect;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            selected == null
                ? '${positions.length} team location${positions.length == 1 ? '' : 's'}'
                : selected!.displayName,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (selected != null) ...[
            if (selected!.updatedAt != null)
              Text(
                'Last update  ${formatLocalDateTime(selected!.updatedAt!)}',
                style: const TextStyle(color: AppColors.muted),
              )
            else
              const Text(
                'Last update  Unknown',
                style: TextStyle(color: AppColors.muted),
              ),
            if (selected!.status.trim().isNotEmpty)
              Text(
                selected!.status,
                style: const TextStyle(color: AppColors.muted),
              ),
            if (selected!.customerName.trim().isNotEmpty)
              Text(
                selected!.customerName,
                style: const TextStyle(color: AppColors.muted),
              ),
          ] else if (positions.isEmpty)
            const Text(
              'Waiting for team location updates.',
              style: TextStyle(color: AppColors.muted),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 140),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: positions.length,
                itemBuilder: (context, index) {
                  final position = positions[index];
                  final updated = position.updatedAt == null
                      ? 'Unknown'
                      : formatLocalDateTime(position.updatedAt!);
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(position.displayName),
                    subtitle: Text('Last update  $updated'),
                    onTap: () => onSelect(position),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
