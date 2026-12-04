import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'config/api_constants.dart';
import 'member.dart';
import 'authen_result.dart';
import 'cart_repository.dart';
import 'session_helper.dart';

class MemberRepository {
  static Future<Map<String, String>> _getHeaders() async {
    final token = await SessionHelper.token;
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Future<AuthenResult> login(String usernameOrEmail, String password) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.login}');
      final res = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({'usernameOrEmail': usernameOrEmail, 'password': password}),
      );
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (res.statusCode == 200) {
        final token = (data['token'] ?? data['data']?['token']) as String?;
        final user = (data['user'] ?? data['data']?['user']) as Map<String, dynamic>?;
        if (token != null && user != null) {
          final member = Member.fromJson(user);
          await SessionHelper.save(
            token: token,
            memberId: member.id,
            email: member.email,
            role: member.roleName,
            fullName: member.fullName,
            phone: member.phoneNumber,
            address: member.address,
            avatarUrl: member.avatarUrl,
          );
          await CartRepository.syncLocalCartToServer();
          return AuthenResult(success: true, message: data['message'] ?? 'Đăng nhập thành công!', data: member);
        }
      }
      return AuthenResult(success: false, message: data['message'] ?? 'Đăng nhập thất bại.');
    } catch (e) {
      return AuthenResult(success: false, message: 'Lỗi kết nối: $e');
    }
  }

  static Future<AuthenResult> googleLogin(String email, String displayName, String? photoUrl) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.oauthLogin}');
      final res = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({
          'provider': 'Google',
          'oauthId': 'google_${email.replaceAll('@', '_').replaceAll('.', '_')}',
          'email': email,
          'fullName': displayName,
          'avatarUrl': photoUrl,
        }),
      );
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (res.statusCode == 200) {
        final token = (data['token'] ?? data['data']?['token']) as String?;
        final user = (data['user'] ?? data['data']?['user']) as Map<String, dynamic>?;
        if (token != null && user != null) {
          final member = Member.fromJson(user);
          await SessionHelper.save(
            token: token,
            memberId: member.id,
            email: member.email,
            role: member.roleName,
            fullName: member.fullName,
            phone: member.phoneNumber,
            address: member.address,
          );
          await CartRepository.syncLocalCartToServer();
          return AuthenResult(success: true, message: 'Đăng nhập Google thành công!', data: member);
        }
      }
      return AuthenResult(success: false, message: data['message'] ?? 'Đăng nhập Google thất bại');
    } catch (e) {
      return AuthenResult(success: false, message: 'Lỗi: $e');
    }
  }

  static Future<AuthenResult> register({
    required String username,
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String? address,
  }) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.register}');
      final res = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({
          'username': username,
          'email': email,
          'password': password,
          'fullName': fullName,
          'phoneNumber': phone,
          'phone': phone,
          'address': address,
        }),
      );
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (res.statusCode == 200 || res.statusCode == 201) {
        // Backend mới không trả mã OTP trong response nữa — mã chỉ có trong Gmail.
        return AuthenResult(
          success: true,
          message: data['message'] ?? 'Đăng ký thành công! Mã OTP đã gửi về Gmail.',
        );
      }
      return AuthenResult(success: false, message: data['message'] ?? 'Đăng ký thất bại.');
    } catch (e) {
      return AuthenResult(success: false, message: 'Lỗi: $e');
    }
  }

  static Future<AuthenResult> resendOtp(String email, String purpose) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}/api/auth/resend-otp');
      final res = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({'email': email, 'purpose': purpose}),
      );
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return AuthenResult(
        success: res.statusCode == 200,
        message: data['message'] ?? (res.statusCode == 200 ? 'Mã OTP đã được gửi lại!' : 'Gửi lại mã thất bại.'),
      );
    } catch (e) {
      return AuthenResult(success: false, message: 'Lỗi: $e');
    }
  }

  static Future<AuthenResult> sendVerificationEmail(String email) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}/api/auth/send-verification-email');
      final res = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({'email': email}),
      );
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      // Backend mới không trả mã OTP trong response nữa — mã chỉ có trong Gmail.
      return AuthenResult(
        success: res.statusCode == 200,
        message: data['message'] ?? (res.statusCode == 200 ? 'Mã xác thực đã được gửi!' : 'Gửi yêu cầu thất bại.'),
      );
    } catch (e) {
      return AuthenResult(success: false, message: 'Lỗi: $e');
    }
  }

  static Future<AuthenResult> verifyEmailOtp(String email, String otp) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.verifyEmail}');
      final res = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({'email': email, 'code': otp}),
      );
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return AuthenResult(
        success: res.statusCode == 200,
        message: data['message'] ?? (res.statusCode == 200 ? 'Xác thực thành công!' : 'Xác thực thất bại.'),
      );
    } catch (e) {
      return AuthenResult(success: false, message: 'Lỗi: $e');
    }
  }

  static Future<AuthenResult> forgotPassword(String email) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.forgotPassword}');
      final res = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({'email': email}),
      );
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      // Backend mới không trả mã OTP trong response nữa — mã chỉ có trong Gmail.
      return AuthenResult(
        success: res.statusCode == 200,
        message: data['message'] ?? (res.statusCode == 200 ? 'Mã xác thực đã được gửi!' : 'Gửi yêu cầu thất bại.'),
      );
    } catch (e) {
      return AuthenResult(success: false, message: 'Lỗi: $e');
    }
  }

  static Future<AuthenResult> resetPassword(String email, String otp, String newPassword) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.resetPassword}');
      final res = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({'email': email, 'code': otp, 'token': otp, 'newPassword': newPassword}),
      );
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return AuthenResult(
        success: res.statusCode == 200,
        message: data['message'] ?? (res.statusCode == 200 ? 'Đặt lại mật khẩu thành công!' : 'Đặt lại mật khẩu thất bại.'),
      );
    } catch (e) {
      return AuthenResult(success: false, message: 'Lỗi: $e');
    }
  }

  static Future<AuthenResult> changePassword(String currentPassword, String newPassword) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.changePassword}');
      final res = await http.post(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        }),
      );
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return AuthenResult(
        success: res.statusCode == 200,
        message: data['message'] ?? (res.statusCode == 200 ? 'Đổi mật khẩu thành công!' : 'Đổi mật khẩu thất bại.'),
      );
    } catch (e) {
      return AuthenResult(success: false, message: 'Lỗi: $e');
    }
  }

  static Future<Member?> getProfile() async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.me}');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        final m = Member.fromJson(jsonDecode(utf8.decode(res.bodyBytes)));
        if (m.avatarUrl != null && m.avatarUrl!.isNotEmpty) {
          await SessionHelper.saveAvatar(m.avatarUrl!);
        }
        return m;
      }
    } catch (_) {}
    return null;
  }

  static Future<AuthenResult> updateProfile({
    required String fullName,
    String? phone,
    String? address,
    String? avatarUrl,
  }) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.updateProfile}');
      final res = await http.put(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({
          'fullName': fullName,
          'phoneNumber': phone,
          'address': address,
          'avatarUrl': avatarUrl,
        }),
      );
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (res.statusCode == 200) {
        final member = Member.fromJson(data);
        await SessionHelper.save(
          token: (await SessionHelper.token) ?? '',
          memberId: member.id,
          email: member.email,
          role: member.roleName,
          fullName: member.fullName,
          phone: member.phoneNumber,
          address: member.address,
          avatarUrl: member.avatarUrl ?? avatarUrl,
        );
        return AuthenResult(success: true, message: 'Cập nhật hồ sơ thành công!', data: member);
      }
      return AuthenResult(success: false, message: data['message'] ?? 'Cập nhật hồ sơ thất bại.');
    } catch (e) {
      return AuthenResult(success: false, message: 'Lỗi: $e');
    }
  }

  static Future<List<Member>> getMembers({String? search, int pageIndex = 1, int pageSize = 10}) async {
    try {
      var query = 'pageIndex=$pageIndex&pageSize=$pageSize';
      if (search != null && search.isNotEmpty) query += '&search=${Uri.encodeComponent(search)}';
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.users}?$query');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        final json = jsonDecode(utf8.decode(res.bodyBytes));
        final items = (json['items'] as List<dynamic>).map((e) => Member.fromJson(e)).toList();
        return items;
      }
    } catch (_) {}
    return [];
  }

  static Future<bool> updateRole(String memberId, int roleId) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.users}/$memberId/role');
      final res = await http.put(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({'roleId': roleId}),
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> toggleStatus(String memberId) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.users}/$memberId/toggle-status');
      final res = await http.put(url, headers: await _getHeaders());
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> getCapturedLaptopImagesInfo() async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}/advancedfeatures/camera/captured-images');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes));
        if (data['success'] == true && data['items'] is List) {
          return {
            'capDirectory': (data['capDirectory'] ?? '').toString(),
            'items': List<Map<String, dynamic>>.from(data['items']),
          };
        }
      }
    } catch (_) {}
    return {'capDirectory': '', 'items': <Map<String, dynamic>>[]};
  }

  static Future<List<Map<String, dynamic>>> getCapturedLaptopImages() async {
    final info = await getCapturedLaptopImagesInfo();
    return List<Map<String, dynamic>>.from(info['items'] as List);
  }

  static Future<String?> uploadAvatar(File file) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}/advancedfeatures/upload-avatar');
      final request = http.MultipartRequest('POST', url);
      final token = await SessionHelper.token;
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.files.add(await http.MultipartFile.fromPath('file', file.path));
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data['success'] == true) {
          return data['url'] as String?;
        }
      }
    } catch (e) {
      debugPrint('Lỗi upload avatar: $e');
    }
    return null;
  }

  static Future<void> logout() async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.logout}');
      await http.post(url, headers: await _getHeaders());
    } catch (_) {}
    await SessionHelper.delete();
    await CartRepository.clearLocalTempCart();
  }
}
