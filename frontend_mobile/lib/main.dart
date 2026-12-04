import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'home_page.dart';
import 'details_page.dart';
import 'cart_page.dart';
import 'login_page.dart';
import 'register_page.dart';
import 'profile_page.dart';
import 'invoice_page.dart';
import 'invoice_details_page.dart';
import 'member_page.dart';
import 'category_page.dart';
import 'product_manage_page.dart';
import 'camera_page.dart';
import 'screens/advanced/map_delivery_screen.dart';
import 'screens/advanced/pdf_management_screen.dart';
import 'db_helper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // SQLite initialization for Desktop Windows / Linux / macOS
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Ensure local database is ready
  await DbHelper.instance.database;

  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HealthCare Store & Health Care App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00796B)),
        useMaterial3: true,
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const HomePage(title: 'HealthCare Store'),
        '/register': (context) => const RegisterPage(title: 'Đăng ký tài khoản'),
        '/login': (context) => const LoginPage(title: 'Đăng nhập'),
        '/member': (context) => const MemberPage(title: 'Quản lý thành viên'),
        '/category': (context) => const CategoryPage(title: 'Quản lý danh mục'),
        '/productManage': (context) => const ProductManagePage(title: 'Quản lý sản phẩm'),
        '/profile': (context) => const ProfilePage(title: 'Hồ sơ cá nhân & Sức khỏe'),
        '/details': (context) => const DetailsPage(title: 'Chi tiết sản phẩm'),
        '/cart': (context) => const CartPage(title: 'Giỏ hàng của bạn'),
        '/invoice': (context) => const InvoicePage(title: 'Quản lý đơn hàng'),
        '/invoiceDetails': (context) => const InvoiceDetailsPage(title: 'Chi tiết đơn hàng'),
        '/camera': (context) => const CameraPage(title: 'Chụp ảnh'),
        '/pdf': (context) => const PdfManagementScreen(),
        '/map': (context) => const MapDeliveryScreen(),
      },
    );
  }
}
