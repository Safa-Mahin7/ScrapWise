import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';

class AdminApi {
  AdminApi({Dio? dio}) : dio = dio ?? ApiClient.instance.dio;

  final Dio dio;

  Future<Map<String, dynamic>> read(String path,
      [Map<String, dynamic>? query]) async {
    final response = await dio.get<Map<String, dynamic>>(
      '/api/auth/admin/$path',
      queryParameters: query,
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> readPlatform(String path,
      [Map<String, dynamic>? query]) async {
    final response = await dio.get<Map<String, dynamic>>(
      '/api/platform/$path',
      queryParameters: query,
    );
    return response.data!;
  }

  Future<Map<String, dynamic>> readRevenue(String path) async {
    final response =
        await dio.get<Map<String, dynamic>>('/api/revenue-rewards/$path');
    return response.data!;
  }

  Future<Map<String, dynamic>> postRevenue(
      String path, Map<String, dynamic> data) async {
    final response = await dio.post<Map<String, dynamic>>(
      '/api/revenue-rewards/$path',
      data: data,
    );
    return response.data!;
  }

  Future<void> writePlatform(String path, Map<String, dynamic> data) =>
      dio.post<void>('/api/platform/admin/$path', data: data);

  Future<Map<String, dynamic>> write(String path,
      [Map<String, dynamic>? data]) async {
    final response = await dio.post<Map<String, dynamic>>(
      '/api/auth/admin/$path',
      data: data,
    );
    return response.data!;
  }
}
