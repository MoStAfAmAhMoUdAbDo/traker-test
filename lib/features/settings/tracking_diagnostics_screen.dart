import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../tracking/diagnostics_config.dart';
import '../../tracking/location_tracking_manager.dart';
import '../../tracking/tracking_counters.dart';

class TrackingDiagnosticsScreen extends StatefulWidget {
  const TrackingDiagnosticsScreen({super.key, required this.tracking});

  final LocationTrackingManager tracking;

  @override
  State<TrackingDiagnosticsScreen> createState() =>
      _TrackingDiagnosticsScreenState();
}

class _TrackingDiagnosticsScreenState extends State<TrackingDiagnosticsScreen> {
  bool _loading = true;
  String? _message;
  List<String> _events = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    if (!diagnosticsActive) {
      setState(() {
        _loading = false;
        _events = const [];
      });
      return;
    }
    await TrackingCounters.instance.initialize();
    try {
      await widget.tracking.refreshStatus();
    } catch (_) {}
    final events = await TrackingCounters.instance.recentEvents();
    if (!mounted) {
      return;
    }
    setState(() {
      _events = events.reversed.take(40).toList();
      _loading = false;
    });
  }

  Future<void> _copyReport() async {
    final report = await TrackingCounters.instance.exportReport(
      trackingState: widget.tracking.state.statusLabel,
      pendingRecords: widget.tracking.state.pendingCount,
    );
    await Clipboard.setData(ClipboardData(text: report));
    if (!mounted) {
      return;
    }
    setState(() => _message = 'Diagnostic report copied.');
  }

  Future<void> _clearReport() async {
    await TrackingCounters.instance.clearReport();
    if (!mounted) {
      return;
    }
    setState(() => _message = 'Diagnostic report cleared.');
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    if (!diagnosticsActive) {
      return const Scaffold(
        body: Center(child: Text('Diagnostics are unavailable.')),
      );
    }

    final totals = TrackingCounters.instance.totals;
    final state = widget.tracking.state;
    return Scaffold(
      appBar: AppBar(title: const Text('Tracking diagnostics')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tracking status',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _row('State', state.statusLabel),
                      _row('Started', totals.trackingStartedAt ?? 'None'),
                      _row('Last save', totals.lastSuccessfulSave ?? 'None'),
                      _row(
                        'Last upload',
                        totals.lastSuccessfulUpload ?? 'None',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Counters',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _row('Callbacks', '${totals.callbacks}'),
                      _row('Accepted', '${totals.accepted}'),
                      _row('SQLite saves', '${totals.sqliteSaveOk}'),
                      _row('SQLite failures', '${totals.sqliteSaveFail}'),
                      _row('API uploads', '${totals.apiOk}'),
                      _row('API failures', '${totals.apiFail}'),
                      _row('Pending', '${state.pendingCount}'),
                      _row('Stream starts', '${totals.streamStarts}'),
                      _row('Start failures', '${totals.startFailures}'),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Recent events',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_events.isEmpty)
                        const Text(
                          'No diagnostic events yet.',
                          style: TextStyle(color: AppColors.muted),
                        )
                      else
                        ..._events.map(
                          (line) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(line),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _message!,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ],
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: _reload,
                  child: const Text('Refresh'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _copyReport,
                  child: const Text('Copy Report'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _clearReport,
                  child: const Text('Clear Diagnostic Report'),
                ),
              ],
            ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(color: AppColors.muted)),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
