import 'package:flutter/foundation.dart';

import '../core/validation/indian_mobile_validator.dart';
import '../services/auth_service.dart';

class AuthViewModel extends ChangeNotifier {
  final AuthService _authService;

  AuthViewModel(this._authService);

  bool isLoading = false;
  String? errorMessage;

  Future<bool> sendOtp(String phoneNumber) async {
    if (!IndianMobileValidator.isValid(phoneNumber)) {
      errorMessage = IndianMobileValidator.message;
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _authService.sendOtp(phoneNumber);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> verifyOtp(String phoneNumber, String otp) async {
    if (!IndianMobileValidator.isValid(phoneNumber)) {
      errorMessage = IndianMobileValidator.message;
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _authService.verifyOtp(phoneNumber, otp);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> resendOtp(String phoneNumber) async {
    if (!IndianMobileValidator.isValid(phoneNumber)) {
      errorMessage = IndianMobileValidator.message;
      notifyListeners();
      return false;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _authService.resendOtp(phoneNumber);
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
