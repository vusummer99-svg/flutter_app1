import 'dart:convert';
import 'package:http/http.dart' as http;
import 'config/api_constants.dart';
import 'health_profile.dart';
import 'session_helper.dart';

class HealthRepository {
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

  static Future<HealthProfile?> getHealthProfile() async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.healthProfile}');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        return HealthProfile.fromJson(jsonDecode(utf8.decode(res.bodyBytes)));
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> updateHealthProfile({
    double? height,
    double? weight,
    String? bloodType,
    String? bloodPressure,
    int? heartRate,
    String? healthNotes,
  }) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.healthProfile}');
      final res = await http.put(
        url,
        headers: await _getHeaders(),
        body: jsonEncode({
          'height': height,
          'weight': weight,
          'bloodType': bloodType,
          'bloodPressure': bloodPressure,
          'heartRate': heartRate,
          'healthNotes': healthNotes,
        }),
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
