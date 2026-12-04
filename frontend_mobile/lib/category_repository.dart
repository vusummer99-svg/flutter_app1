import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'config/api_constants.dart';
import 'category.dart';
import 'session_helper.dart';

class CategoryRepository {
  static Future<Map<String, String>> _getHeaders({bool isMultipart = false}) async {
    final token = await SessionHelper.token;
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (!isMultipart) {
      headers['Content-Type'] = 'application/json';
    }
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Future<List<Category>> getCategories() async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.categories}');
      final res = await http.get(url, headers: await _getHeaders());
      if (res.statusCode == 200) {
        final List<dynamic> jsonList = jsonDecode(utf8.decode(res.bodyBytes));
        return jsonList.map((e) => Category.fromJson(e)).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> addCategory(String name, String? description, int displayOrder, {File? imageFile}) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.categories}');
      final req = http.MultipartRequest('POST', url);
      req.headers.addAll(await _getHeaders(isMultipart: true));
      req.fields['name'] = name;
      if (description != null) req.fields['description'] = description;
      req.fields['displayOrder'] = displayOrder.toString();
      req.fields['isActive'] = 'true';
      if (imageFile != null && await imageFile.exists()) {
        req.files.add(await http.MultipartFile.fromPath('imageFile', imageFile.path));
      }
      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return {'success': res.statusCode == 200 || res.statusCode == 201, 'message': data['message'] ?? 'Thêm danh mục thành công!'};
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }

  static Future<Map<String, dynamic>> updateCategory(int id, String name, String? description, int displayOrder, {File? imageFile}) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.categories}/$id');
      final req = http.MultipartRequest('PUT', url);
      req.headers.addAll(await _getHeaders(isMultipart: true));
      req.fields['name'] = name;
      if (description != null) req.fields['description'] = description;
      req.fields['displayOrder'] = displayOrder.toString();
      req.fields['isActive'] = 'true';
      if (imageFile != null && await imageFile.exists()) {
        req.files.add(await http.MultipartFile.fromPath('imageFile', imageFile.path));
      }
      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return {'success': res.statusCode == 200, 'message': data['message'] ?? 'Cập nhật danh mục thành công!'};
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }

  static Future<Map<String, dynamic>> deleteCategory(int id) async {
    try {
      final url = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.categories}/$id');
      final res = await http.delete(url, headers: await _getHeaders());
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      return {
        'success': res.statusCode == 200,
        'message': data['message'] ?? (res.statusCode == 200 ? 'Đã xóa danh mục' : 'Không thể xóa danh mục'),
      };
    } catch (e) {
      return {'success': false, 'message': '$e'};
    }
  }
}
