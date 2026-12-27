import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../../core/network/json_read.dart';
import 'team_position.dart';

class TeamPositionsApi {
  TeamPositionsApi({Dio? dio}) : _dio = dio ?? createApiClient();

  final Dio _dio;

  Future<List<TeamPosition>> fetch({
    required String token,
    required String companyId,
  }) async {
    if (token.isEmpty || companyId.isEmpty) {
      throw const TeamPositionsException(
        'Sign in again to load team locations.',
      );
    }

    final response = await _dio.get<dynamic>(
      ApiConfig.teamPositionsPath,
      options: Options(
        headers: {
          'Authorization': 'Bearer $token',
          'CompanyId': ApiConfig.companyId,
          'X-Culture': 'en',
        },
      ),
    );

    final body = asStringKeyMap(response.data);
    if (readJson(body, 'Success', 'success') != true) {
      throw TeamPositionsException(
        (readJson(body, 'Message', 'message') ??
                'Team locations could not be loaded.')
            .toString(),
      );
    }

    final data = readJson(body, 'Data', 'data');
    if (data is! List) {
      return const [];
    }

    return data
        .whereType<Map>()
        .map((item) => TeamPosition.fromJson(item))
        .toList();
  }
}

class TeamPositionsException implements Exception {
  const TeamPositionsException(this.message);

  final String message;

  @override
  String toString() => message;
}
