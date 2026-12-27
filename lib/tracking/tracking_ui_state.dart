class TrackingUiState {
  const TrackingUiState({
    required this.isActive,
    required this.isBusy,
    required this.statusLabel,
    required this.permissionLabel,
    required this.permissionHelp,
    required this.lastRecordedLabel,
    required this.pendingCount,
    required this.totalCount,
    required this.syncedCount,
    required this.showBackgroundDisclosure,
    required this.showBatteryHelp,
    required this.showPreciseLocationHelp,
    this.latestLatitude,
    this.latestLongitude,
    this.latestAccuracy,
    this.errorMessage,
  });

  final bool isActive;
  final bool isBusy;
  final String statusLabel;
  final String permissionLabel;
  final String permissionHelp;
  final String lastRecordedLabel;
  final int pendingCount;
  final int totalCount;
  final int syncedCount;
  final bool showBackgroundDisclosure;
  final bool showBatteryHelp;
  final bool showPreciseLocationHelp;
  final double? latestLatitude;
  final double? latestLongitude;
  final double? latestAccuracy;
  final String? errorMessage;

  factory TrackingUiState.initial() {
    return const TrackingUiState(
      isActive: false,
      isBusy: false,
      statusLabel: 'Stopped',
      permissionLabel: 'Checking permissions',
      permissionHelp: '',
      lastRecordedLabel: 'None yet',
      pendingCount: 0,
      totalCount: 0,
      syncedCount: 0,
      showBackgroundDisclosure: false,
      showBatteryHelp: false,
      showPreciseLocationHelp: false,
    );
  }

  TrackingUiState copyWith({
    bool? isActive,
    bool? isBusy,
    String? statusLabel,
    String? permissionLabel,
    String? permissionHelp,
    String? lastRecordedLabel,
    int? pendingCount,
    int? totalCount,
    int? syncedCount,
    double? latestLatitude,
    double? latestLongitude,
    double? latestAccuracy,
    bool clearLatestLocation = false,
    bool? showBackgroundDisclosure,
    bool? showBatteryHelp,
    bool? showPreciseLocationHelp,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TrackingUiState(
      isActive: isActive ?? this.isActive,
      isBusy: isBusy ?? this.isBusy,
      statusLabel: statusLabel ?? this.statusLabel,
      permissionLabel: permissionLabel ?? this.permissionLabel,
      permissionHelp: permissionHelp ?? this.permissionHelp,
      lastRecordedLabel: lastRecordedLabel ?? this.lastRecordedLabel,
      pendingCount: pendingCount ?? this.pendingCount,
      totalCount: totalCount ?? this.totalCount,
      syncedCount: syncedCount ?? this.syncedCount,
      latestLatitude: clearLatestLocation
          ? null
          : (latestLatitude ?? this.latestLatitude),
      latestLongitude: clearLatestLocation
          ? null
          : (latestLongitude ?? this.latestLongitude),
      latestAccuracy: clearLatestLocation
          ? null
          : (latestAccuracy ?? this.latestAccuracy),
      showBackgroundDisclosure:
          showBackgroundDisclosure ?? this.showBackgroundDisclosure,
      showBatteryHelp: showBatteryHelp ?? this.showBatteryHelp,
      showPreciseLocationHelp:
          showPreciseLocationHelp ?? this.showPreciseLocationHelp,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
