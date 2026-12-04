import 'package:shared_preferences/shared_preferences.dart';

class SessionHelper {
  static const String _keyToken = 'auth_token';
  static const String _keyMemberId = 'member_id';
  static const String _keyEmail = 'email';
  static const String _keyRole = 'role';
  static const String _keyFullName = 'full_name';
  static const String _keyPhone = 'phone';
  static const String _keyAddress = 'address';
  static const String _keyAvatarUrl = 'avatar_url';

  static Future<void> save({
    required String token,
    required String memberId,
    required String email,
    required String role,
    required String fullName,
    String? phone,
    String? address,
    String? avatarUrl,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, token);
    await prefs.setString(_keyMemberId, memberId);
    await prefs.setString(_keyEmail, email);
    await prefs.setString(_keyRole, role);
    await prefs.setString(_keyFullName, fullName);
    if (phone != null) await prefs.setString(_keyPhone, phone);
    if (address != null) await prefs.setString(_keyAddress, address);
    if (avatarUrl != null) await prefs.setString(_keyAvatarUrl, avatarUrl);
  }

  static Future<void> saveAvatar(String avatarUrl) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAvatarUrl, avatarUrl);
  }

  static Future<String?> get token async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyToken);
  }

  static Future<String?> get memberId async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyMemberId);
  }

  static Future<String?> get email async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyEmail);
  }

  static Future<String?> get role async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyRole);
  }

  static Future<String?> get fullName async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyFullName);
  }

  static Future<String?> get phone async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyPhone);
  }

  static Future<String?> get address async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAddress);
  }

  static Future<String?> get avatarUrl async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAvatarUrl);
  }

  static Future<bool> get isAdmin async {
    final r = await role;
    return r != null && (r.toLowerCase() == 'admin' || r == '1');
  }

  static Future<bool> get isLoggedIn async {
    final t = await token;
    return t != null && t.isNotEmpty;
  }

  static Future<void> delete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyMemberId);
    await prefs.remove(_keyEmail);
    await prefs.remove(_keyRole);
    await prefs.remove(_keyFullName);
    await prefs.remove(_keyAvatarUrl);
  }
}
