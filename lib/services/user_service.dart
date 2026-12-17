import 'dart:io';

import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../models/user_model.dart';

class UserPage {
  final List<UserModel> users;
  final bool hasMore;
  final int? nextPage;
  final int? total;

  const UserPage({
    required this.users,
    required this.hasMore,
    required this.nextPage,
    this.total,
  });
}

class _ImageFormat {
  final String suffix;
  final String subtype;

  const _ImageFormat(this.suffix, this.subtype);
}

Future<_ImageFormat> _detectImageFormat(File image) async {
  final chunks = await image.openRead(0, 16).toList();
  final header = <int>[];
  for (final chunk in chunks) {
    header.addAll(chunk);
  }

  if (header.length >= 3 &&
      header[0] == 0xff &&
      header[1] == 0xd8 &&
      header[2] == 0xff) {
    return const _ImageFormat('.jpg', 'jpeg');
  }

  if (header.length >= 8 &&
      header[0] == 0x89 &&
      header[1] == 0x50 &&
      header[2] == 0x4e &&
      header[3] == 0x47 &&
      header[4] == 0x0d &&
      header[5] == 0x0a &&
      header[6] == 0x1a &&
      header[7] == 0x0a) {
    return const _ImageFormat('.png', 'png');
  }

  if (header.length >= 12 &&
      header[0] == 0x52 &&
      header[1] == 0x49 &&
      header[2] == 0x46 &&
      header[3] == 0x46 &&
      header[8] == 0x57 &&
      header[9] == 0x45 &&
      header[10] == 0x42 &&
      header[11] == 0x50) {
    return const _ImageFormat('.webp', 'webp');
  }

  throw const FormatException(
    'Only JPG, JPEG, PNG and WEBP images are supported.',
  );
}

class UserService {
  final ApiClient _apiClient;

  UserService(this._apiClient);

  Future<UserPage> fetchUsers({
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

      final hasMore = data['has_more'] as bool? ?? users.length == limit;
      final nextPageValue = data['next_page'];
      final nextPage = nextPageValue is num
          ? nextPageValue.toInt()
          : (hasMore ? page + 1 : null);
      final totalValue = data['total'];

      return UserPage(
        users: users,
        hasMore: hasMore,
        nextPage: nextPage,
        total: totalValue is num ? totalValue.toInt() : null,
      );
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
      MultipartFile? imageFile;
      if (image != null) {
        final format = await _detectImageFormat(image);
        imageFile = await MultipartFile.fromFile(
          image.path,
          filename: 'profile${format.suffix}',
          contentType: DioMediaType('image', format.subtype),
        );
      }

      final formData = FormData.fromMap({
        'name': name,
        'phone_number': phoneNumber,
        'age': age.toString(),
        'image': ?imageFile,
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
    } on FormatException catch (error) {
      throw Exception(error.message);
    } catch (error) {
      final message = error.toString().replaceFirst('Exception: ', '');
      if (message.toLowerCase().contains('image')) {
        throw Exception(message);
      }
      throw Exception('Unable to add user. Please try again.');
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
