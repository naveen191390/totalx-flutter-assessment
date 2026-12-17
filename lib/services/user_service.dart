import 'dart:io';

import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../models/user_model.dart';

class UserService {
  final ApiClient _apiClient;

  UserService(this._apiClient);

  Future<List<UserModel>> fetchUsers({
    required int page,
    required int limit,
    String search = '',
    String? ageCategory,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        'users',
        queryParameters: {
          'page': page,
          'limit': limit,
          if (search.isNotEmpty) 'search': search,
          'age_category': ?ageCategory,
        },
      );

      final data = response.data as Map<String, dynamic>;
      final users = (data['users'] as List<dynamic>? ?? [])
          .map((item) => UserModel.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();

      return users;
    } on DioException catch (error) {
      throw Exception(_messageForError(error, fallback: 'Unable to load users.'));
    }
  }

  Future<UserModel> createUser({
    required String name,
    required String phoneNumber,
    required int age,
    File? image,
  }) async {
    try {
      final formData = FormData.fromMap({
        'name': name,
        'phone_number': phoneNumber,
        'age': age.toString(),
        if (image != null)
          'image': await MultipartFile.fromFile(
            image.path,
            filename: image.uri.pathSegments.last,
          ),
      });

      final response = await _apiClient.dio.post(
        'users',
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );

      final data = response.data as Map<String, dynamic>;
      return UserModel(
        id: (data['user_id'] as num).toInt(),
        name: name,
        phoneNumber: phoneNumber,
        age: age,
      );
    } on DioException catch (error) {
      throw Exception(_messageForError(error, fallback: 'Unable to add user.'));
    }
  }

  String _messageForError(DioException error, {required String fallback}) {
    final data = error.response?.data;
    if (data is Map && data['message'] is String) {
      return data['message'] as String;
    }
    if (error.response?.statusCode == 413) {
      return 'Image must be 5 MB or smaller.';
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return 'Could not reach the server. Check your network and backend.';
      default:
        return fallback;
    }
  }
}
