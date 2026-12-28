import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../core/network/api_config.dart';
import '../core/network/json_read.dart';
import 'location_record.dart';
import 'tracking_counters.dart';

class LocationPingApi {
  LocationPingApi({Dio? dio}) : _dio = dio ?? createApiClient();

  final Dio _dio;

  Future<void> ping({
    required String token,
    required String companyId,
    required String userId,
    required LocationRecord record,
  }) async {
    if (token.isEmpty || companyId.isEmpty || userId.isEmpty) {
      throw const LocationPingException('Sign in again to upload location.');
    }

    TrackingCounters.instance.addApiRequest();
    final response = await _dio.post<dynamic>(
      ApiConfig.locationPingPath,
      data: {
        'userId': userId,
        'lat': record.latitude,
        'lng': record.longitude,
        'at': record.recordedAt.toUtc().toIso8601String(),
        'accuracyM': record.accuracy,
      },
      options: Options(
        headers: {
          'Authorization': 'Bearer $token',
          'CompanyId': ApiConfig.companyId,
          'UserId': userId,
          'X-Culture': 'en',
          'Content-Type': 'application/json',
        },
      ),
    );

    final body = asStringKeyMap(response.data);
    final success = readJson(body, 'Success', 'success');
    if (success == false) {
      throw LocationPingException(
        (readJson(body, 'Message', 'message') ??
                'Location upload was rejected.')
            .toString(),
      );
    }
  }
}

class LocationPingException implements Exception {
  const LocationPingException(this.message);

  final String message;

  @override
  String toString() => message;
}
