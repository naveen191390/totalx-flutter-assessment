class UserModel {
  final int id;
  final String name;
  final String phoneNumber;
  final int age;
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
    return UserModel(
      id: json['id'],
      name: json['name'],
      phoneNumber: json['phone_number'],
      age: json['age'],
      imagePath: json['image_path'],
      createdAt: json['created_at'],
    );
  }
}
