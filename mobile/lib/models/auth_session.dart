class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.userId,
    required this.role,
  });

  final String accessToken;
  final String userId;
  final String role;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      accessToken: json['access_token'] as String,
      userId: json['user_id'] as String,
      role: json['role'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'access_token': accessToken,
      'user_id': userId,
      'role': role,
    };
  }
}
