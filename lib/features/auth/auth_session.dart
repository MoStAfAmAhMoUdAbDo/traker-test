class AuthSession {
  const AuthSession({
    required this.token,
    required this.refreshToken,
    required this.userId,
    required this.companyId,
    required this.name,
    required this.email,
    this.isManager = false,
  });

  final String token;
  final String refreshToken;
  final String userId;
  final String companyId;
  final String name;
  final String email;
  final bool isManager;
}
