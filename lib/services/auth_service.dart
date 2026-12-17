import 'package:dio/dio.dart';

import '../core/network/api_client.dart';

class AuthService {
  final ApiClient _apiClient;

  AuthService(this._apiClient);

  Future<Map<String, dynamic>> sendOtp(String phoneNumber) async {
    try {
      final response = await _apiClient.dio.post(
        'auth/send-otp',
        data: {'phone_number': phoneNumber},
      );

      return Map<String, dynamic>.from(response.data);
    } on DioException catch (error) {
      throw Exception(_messageForError(error, fallback: 'Unable to send OTP. Please try again.'));
    }
  }

  Future<Map<String, dynamic>> verifyOtp(String phoneNumber, String otp) async {
    try {
      final response = await _apiClient.dio.post(
        'auth/verify-otp',
        data: {'phone_number': phoneNumber, 'otp': otp},
      );

      return Map<String, dynamic>.from(response.data);
    } on DioException catch (error) {
      throw Exception(_messageForError(error, fallback: 'OTP verification failed.'));
    }
  }

  Future<Map<String, dynamic>> resendOtp(String phoneNumber) async {
    try {
      final response = await _apiClient.dio.post(
        'auth/resend-otp',
        data: {'phone_number': phoneNumber},
      );

      return Map<String, dynamic>.from(response.data);
    } on DioException catch (error) {
      throw Exception(_messageForError(error, fallback: 'Unable to resend OTP.'));
    }
  }

  String _messageForError(DioException error, {required String fallback}) {
    final data = error.response?.data;
    if (data is Map && data['message'] is String) {
      return data['message'] as String;
    }

    final statusCode = error.response?.statusCode;
    if (statusCode == 503) {
      return 'OTP service is not configured on the server. Please contact support.';
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Could not connect to the server. Check the server and network, then try again.';
      case DioExceptionType.connectionError:
        return 'Could not reach the server. Make sure your phone and laptop are on the same network and the backend is running.';
      case DioExceptionType.badResponse:
        return fallback;
      default:
        return fallback;
    }
  }
}
