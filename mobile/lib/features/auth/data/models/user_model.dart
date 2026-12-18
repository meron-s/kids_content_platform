class UserModel {
  final String id;
  final String email;
  final String? phone;
  final String role;
  final String status;
  final String? fullName;
  final String? avatarUrl;

  UserModel({
    required this.id,
    required this.email,
    this.phone,
    required this.role,
    required this.status,
    this.fullName,
    this.avatarUrl,
  });

  UserModel copyWith({
    String? id,
    String? email,
    String? phone,
    String? role,
    String? status,
    String? fullName,
    String? avatarUrl,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      status: status ?? this.status,
      fullName: fullName ?? this.fullName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final userObj = json['user'] as Map<String, dynamic>? ?? json;
    final parentProfile =
        json['parentProfile'] as Map<String, dynamic>? ??
        userObj['parentProfile'] as Map<String, dynamic>?;
    final creatorProfile =
        json['creatorProfile'] as Map<String, dynamic>? ??
        userObj['creatorProfile'] as Map<String, dynamic>?;

    return UserModel(
      id: userObj['id'] as String? ?? '',
      email: userObj['email'] as String? ?? '',
      phone: userObj['phone'] as String?,
      role: (userObj['role'] as String? ?? json['role'] as String? ?? 'PARENT')
          .toUpperCase(),
      status: userObj['status'] as String? ?? 'ACTIVE',
      fullName:
          parentProfile?['fullName'] as String? ??
          creatorProfile?['displayName'] as String? ??
          userObj['fullName'] as String? ??
          json['fullName'] as String?,
      avatarUrl:
          parentProfile?['avatarUrl'] as String? ??
          creatorProfile?['avatarUrl'] as String? ??
          userObj['avatarUrl'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'phone': phone,
      'role': role,
      'status': status,
      'fullName': fullName,
      'avatarUrl': avatarUrl,
    };
  }
}
