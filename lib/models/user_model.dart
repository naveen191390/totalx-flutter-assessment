class UserModel {
  final int id;
  final String name;
  final String phoneNumber;
  final int? age;
  final String? imagePath;
  final String? createdAt;

  UserModel({
    required this.id,
    required this.name,
    required this.phoneNumber,
    required this.age,
    this.imagePath,
    this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawAge = json['age'];
    final age = rawAge is num
        ? rawAge.toInt()
        : int.tryParse(rawAge?.toString() ?? '');

    return UserModel(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String? ?? '').trim(),
      phoneNumber: (json['phone_number'] as String? ?? '').trim(),
      age: age,
      imagePath: json['image_path'] as String?,
      createdAt: json['created_at'] as String?,
    );
  }

  String get ageText => age?.toString() ?? 'N/A';

  String get formattedPhoneNumber {
    final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) {
      return '+91 ${digits.substring(0, 5)} ${digits.substring(5)}';
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      return '+91 ${digits.substring(2, 7)} ${digits.substring(7)}';
    }
    return phoneNumber;
  }
}
