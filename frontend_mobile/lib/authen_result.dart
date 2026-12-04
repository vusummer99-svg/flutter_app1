class AuthenResult {
  final bool success;
  final String message;
  final dynamic data;

  AuthenResult({
    required this.success,
    required this.message,
    this.data,
  });
}
