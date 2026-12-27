import '../../core/network/json_read.dart';

class TeamPosition {
  const TeamPosition({
    required this.userId,
    required this.name,
    required this.nameEn,
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
    required this.status,
    required this.customerName,
  });

  final String userId;
  final String name;
  final String nameEn;
  final double? latitude;
  final double? longitude;
  final DateTime? updatedAt;
  final String status;
  final String customerName;

  String get displayName {
    final local = name.trim();
    if (local.isNotEmpty) {
      return local;
    }
    final english = nameEn.trim();
    if (english.isNotEmpty) {
      return english;
    }
    return userId;
  }

  bool get hasCoordinates => latitude != null && longitude != null;

  factory TeamPosition.fromJson(Map<dynamic, dynamic> json) {
    return TeamPosition(
      userId: (readJson(json, 'UserId', 'userId') ?? '').toString(),
      name: (readJson(json, 'Name', 'name') ?? '').toString(),
      nameEn: (readJson(json, 'NameEn', 'nameEn') ?? '').toString(),
      latitude: _asDouble(readJson(json, 'Lat', 'lat')),
      longitude: _asDouble(readJson(json, 'Lng', 'lng')),
      updatedAt: _asDate(readJson(json, 'UpdatedAt', 'updatedAt')),
      status: (readJson(json, 'Status', 'status') ?? '').toString(),
      customerName: (readJson(json, 'CustomerName', 'customerName') ?? '')
          .toString(),
    );
  }
}

double? _asDouble(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value);
  }
  return null;
}

DateTime? _asDate(dynamic value) {
  if (value is DateTime) {
    return value;
  }
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value);
  }
  return null;
}
