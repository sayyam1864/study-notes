class UserModel {
  final int id;
  final String email;
  final String token;

  const UserModel({
    required this.id,
    required this.email,
    required this.token,
  });

  factory UserModel.fromJson(Map<String, dynamic> json, String token) {
    return UserModel(
      id: json['user_id'] as int,
      email: json['email'] as String? ?? '',
      token: token,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
      };
}
