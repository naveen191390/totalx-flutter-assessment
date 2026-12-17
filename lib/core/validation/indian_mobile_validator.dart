final class IndianMobileValidator {
  static const pattern = r'^[6-9][0-9]{9}$';
  static const message =
      'Mobile number must be 10 digits and start with 6, 7, 8 or 9';

  static bool isValid(String value) => RegExp(pattern).hasMatch(value);
}
