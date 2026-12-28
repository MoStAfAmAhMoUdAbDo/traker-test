import 'package:material_ui/material_ui.dart';

import '../../core/formatters/app_date_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../tracking/location_record.dart';
import '../../tracking/location_repository.dart';
import '../../tracking/location_tracking_manager.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.tracking, this.repository});

  final LocationTrackingManager tracking;
  final LocationRepository? repository;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final LocationRepository _repository;
  List<LocationRecord> _records = const [];
  bool _loading = true;
  late int _totalCount;
  late int _pendingCount;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? LocationRepository();
    _totalCount = widget.tracking.state.totalCount;
    _pendingCount = widget.tracking.state.pendingCount;
    widget.tracking.addListener(_onTrackingChanged);
    _reload();
  }

  @override
  void dispose() {
    widget.tracking.removeListener(_onTrackingChanged);
    super.dispose();
  }

  void _onTrackingChanged() {
    final state = widget.tracking.state;
    if (state.totalCount == _totalCount &&
        state.pendingCount == _pendingCount) {
      return;
    }
    _totalCount = state.totalCount;
    _pendingCount = state.pendingCount;
    _reload();
  }

  Future<void> _reload() async {
    final records = await _repository.allRecords();
    if (!mounted) {
      return;
    }
    setState(() {
      _records = records;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _records.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No location history yet. Recorded points will appear here and stay available offline.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _records.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final record = _records[index];
                return AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              formatLocalDate(record.recordedAt),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            record.pendingSync ? 'Pending' : 'Synced',
                            style: TextStyle(
                              color: record.pendingSync
                                  ? AppColors.warning
                                  : AppColors.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatLocalTime(record.recordedAt),
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${formatCoordinate(record.latitude)}, ${formatCoordinate(record.longitude)}',
                      ),
                      Text(
                        'Accuracy  ${record.accuracy.toStringAsFixed(1)} m',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
