import 'package:material_ui/material_ui.dart';

import '../../core/formatters/app_date_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../tracking/location_tracking_manager.dart';
import '../../tracking/tracking_ui_state.dart';
import '../auth/auth_controller.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.tracking,
    required this.auth,
    this.onOpenMap,
    required this.onOpenSettings,
  });

  final LocationTrackingManager tracking;
  final AuthController auth;
  final VoidCallback? onOpenMap;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([tracking, auth]),
      builder: (context, _) {
        final state = tracking.state;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              auth.isManager ? 'Manager Dashboard' : 'Employee Dashboard',
            ),
            actions: [
              IconButton(
                tooltip: 'Settings',
                onPressed: onOpenSettings,
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Welcome, ${auth.displayName}',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (auth.displayEmail.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  auth.displayEmail,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ],
              if ((auth.profile?.jobTitle ?? '').isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  auth.profile!.jobTitle,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ],
              const SizedBox(height: 16),
              _StatusCard(tracking: tracking, state: state),
              const SizedBox(height: 12),
              _StatsRow(state: state),
              const SizedBox(height: 12),
              _LocationPreview(
                state: state,
                onOpenMap: auth.isManager ? onOpenMap : null,
              ),
              const SizedBox(height: 12),
              _PermissionCard(tracking: tracking, state: state),
            ],
          ),
        );
      },
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.tracking, required this.state});

  final LocationTrackingManager tracking;
  final TrackingUiState state;

  @override
  Widget build(BuildContext context) {
    final active = state.isActive;
    final color = active ? AppColors.success : AppColors.muted;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                active ? Icons.my_location : Icons.location_disabled_outlined,
                color: color,
              ),
              const SizedBox(width: 8),
              Text(
                active ? 'Tracking is on' : 'Tracking is off',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Last recorded: ${state.lastRecordedLabel}',
            style: const TextStyle(color: AppColors.muted),
          ),
          if (state.errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              state.errorMessage!,
              style: const TextStyle(color: AppColors.error),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: state.isBusy || state.isActive
                      ? null
                      : () => tracking.start(),
                  child: const Text('Start tracking'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: state.isBusy || !state.isActive
                      ? null
                      : () => tracking.stop(),
                  child: const Text('Stop tracking'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.state});

  final TrackingUiState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(label: 'Recorded', value: '${state.totalCount}'),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(label: 'Pending', value: '${state.pendingCount}'),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(label: 'Synced', value: '${state.syncedCount}'),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _LocationPreview extends StatelessWidget {
  const _LocationPreview({required this.state, this.onOpenMap});

  final TrackingUiState state;
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final hasLocation =
        state.latestLatitude != null && state.latestLongitude != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Latest location',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 8),
          if (!hasLocation)
            const Text(
              'No location has been recorded yet.',
              style: TextStyle(color: AppColors.muted),
            )
          else ...[
            Text('Latitude  ${formatCoordinate(state.latestLatitude!)}'),
            Text('Longitude  ${formatCoordinate(state.latestLongitude!)}'),
            const SizedBox(height: 4),
            Text(
              state.lastRecordedLabel,
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
          if (onOpenMap != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onOpenMap,
              child: const Text('Open team live map'),
            ),
          ],
        ],
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({required this.tracking, required this.state});

  final LocationTrackingManager tracking;
  final TrackingUiState state;

  @override
  Widget build(BuildContext context) {
    final ready =
        state.permissionLabel == 'Always allowed' ||
        state.permissionLabel == 'While in use only';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Permissions',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            state.permissionLabel,
            style: TextStyle(
              color: ready ? AppColors.success : AppColors.warning,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (state.permissionHelp.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              state.permissionHelp,
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
          if (state.showPreciseLocationHelp) ...[
            const SizedBox(height: 8),
            const Text(
              'Precise Location is off. Turn it on in system settings for more accurate records.',
              style: TextStyle(color: AppColors.warning),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => tracking.openFixSettings(),
            child: const Text('Open system settings'),
          ),
        ],
      ),
    );
  }
}
