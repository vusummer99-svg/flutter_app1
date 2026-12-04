import 'dart:io';
import 'package:flutter/foundation.dart';

class ApiConstants {
  // Use 10.0.2.2 for Android emulator, localhost for Windows desktop / iOS / Web
  static String get baseUrl {
    if (kIsWeb) return 'http://localhost:5000/api';
    if (Platform.isAndroid) return 'http://10.0.2.2:5000/api';
    return 'http://localhost:5000/api';
  }

  // Base domain for static images
  static String get baseDomain {
    if (kIsWeb) return 'http://localhost:5000';
    if (Platform.isAndroid) return 'http://10.0.2.2:5000';
    return 'http://localhost:5000';
  }

  // Auth endpoints
  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String logout = '/auth/logout';
  static const String changePassword = '/auth/change-password';
  static const String forgotPassword = '/auth/forgot-password';
  static const String resetPassword = '/auth/reset-password';
  static const String verifyEmail = '/auth/verify-email';
  static const String sendVerificationEmail = '/auth/send-verification-email';
  static const String oauthLogin = '/auth/oauth-login';
  static const String me = '/auth/me';
  static const String updateProfile = '/auth/profile';

  // Users & Roles (Admin)
  static const String users = '/users';
  static const String roles = '/roles';

  // Categories
  static const String categories = '/categories';

  // Products
  static const String products = '/products';
  static const String latestProducts = '/products/latest';

  // Cart
  static const String cart = '/cart';

  // Orders
  static const String orders = '/orders';
  static const String myOrders = '/orders/my-orders';
  static const String adminOrders = '/orders/admin';

  // Payments
  static const String vietQr = '/payments/vietqr';
  static const String vnpayUrl = '/payments/vnpay-url';

  // Health Profile
  static const String healthProfile = '/healthprofile/me';

  // Helper to resolve image URL across Android emulator, Windows desktop, and Web
  static String resolveImageUrl(String? url) {
    if (url == null || url.trim().isEmpty) return '';
    String clean = url.trim();
    if (!kIsWeb && Platform.isAndroid) {
      clean = clean
          .replaceAll('localhost:5000', '10.0.2.2:5000')
          .replaceAll('127.0.0.1:5000', '10.0.2.2:5000');
    }
    if (!clean.startsWith('http://') && !clean.startsWith('https://')) {
      if (!clean.startsWith('/')) clean = '/$clean';
      clean = '$baseDomain$clean';
    }
    return clean;
  }
}
