import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_config.dart';
import '../../core/network/json_read.dart';

class ProfileApi {
  ProfileApi({Dio? dio}) : _dio = dio ?? createApiClient();

  final Dio _dio;

  Future<EmployeeProfile?> fetch({
    required String token,
    required String companyId,
  }) async {
    if (token.isEmpty || companyId.isEmpty) {
      return null;
    }

    final response = await _dio.get<dynamic>(
      ApiConfig.profilePath,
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
      return null;
    }
    final data = asStringKeyMap(readJson(body, 'Data', 'data'));
    if (data.isEmpty) {
      return null;
    }
    return EmployeeProfile(
      name: (readJson(data, 'Name', 'name') ?? '').toString(),
      email: (readJson(data, 'Email', 'email') ?? '').toString(),
      jobTitle: (readJson(data, 'JobTitle', 'jobTitle') ?? '').toString(),
      department: (readJson(data, 'Department', 'department') ?? '').toString(),
    );
  }
}

class EmployeeProfile {
  const EmployeeProfile({
    required this.name,
    required this.email,
    required this.jobTitle,
    required this.department,
  });

  final String name;
  final String email;
  final String jobTitle;
  final String department;
}
