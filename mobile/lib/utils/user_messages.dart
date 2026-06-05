String friendlyErrorMessage(
  Object error, {
  String fallback = 'Đã có lỗi xảy ra. Vui lòng thử lại.',
}) {
  final text = error.toString().trim();
  final lower = text.toLowerCase();

  if (lower.contains('socketexception') ||
      lower.contains('clientexception') ||
      lower.contains('connection refused') ||
      lower.contains('connection failed') ||
      lower.contains('failed host lookup') ||
      lower.contains('network is unreachable') ||
      lower.contains('operation not permitted') ||
      lower.contains('timed out')) {
    return 'Không thể kết nối máy chủ. Vui lòng kiểm tra Wi-Fi hoặc địa chỉ backend.';
  }

  if (lower.contains('401') ||
      lower.contains('unauthorized') ||
      lower.contains('invalid') && lower.contains('credential') ||
      lower.contains('email') && lower.contains('password') ||
      lower.contains('mật khẩu') && lower.contains('không đúng')) {
    return 'Email hoặc mật khẩu không đúng.';
  }

  if (lower.contains('camera') ||
      lower.contains('permission') ||
      lower.contains('quyền')) {
    return 'Không thể mở camera. Vui lòng cấp quyền camera.';
  }

  if (_looksTechnical(lower)) {
    return fallback;
  }

  return text.isEmpty ? fallback : text;
}

bool _looksTechnical(String lower) {
  return lower.contains('exception') ||
      lower.contains('stack') ||
      lower.contains('errno') ||
      lower.contains('uri=') ||
      lower.contains('http://') ||
      lower.contains('https://');
}
