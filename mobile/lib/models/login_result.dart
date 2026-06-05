class LoginResult {
  const LoginResult({
    required this.accessToken,
    required this.userId,
    required this.role,
    required this.expiresInSeconds,
  });

  final String accessToken;
  final String userId;
  final String role;
  final int expiresInSeconds;

  factory LoginResult.fromJson(Map<String, dynamic> json) {
    return LoginResult(
      accessToken: json['access_token'] as String,
      userId: json['user_id'] as String,
      role: json['role'] as String,
      expiresInSeconds: json['expires_in_seconds'] as int,
    );
  }
}
