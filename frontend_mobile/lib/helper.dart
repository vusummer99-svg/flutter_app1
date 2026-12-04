import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ', decimalDigits: 0);
final dateFormat = DateFormat('dd/MM/yyyy');
final dateTimeFormat = DateFormat('HH:mm dd/MM/yyyy');

void showMessage(BuildContext context, String msg, {bool isError = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red : const Color(0xFF00796B),
      duration: const Duration(seconds: 2),
    ),
  );
}

class Helper {
  static String formatCurrency(double amount) => currencyFormat.format(amount);
  static String formatDate(DateTime date) => dateFormat.format(date);

  /// Mở bộ chọn tệp: Trên mobile (Android/iOS) dùng Gallery picker, trên Desktop dùng File Explorer
  static Future<File?> pickFileFromDisk() async {
    try {
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        return await pickFromGallery();
      }

      const XTypeGroup typeGroup = XTypeGroup(
        label: 'images',
        extensions: <String>['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp'],
      );
      final XFile? file = await openFile(acceptedTypeGroups: <XTypeGroup>[typeGroup]);
      if (file != null) {
        return File(file.path);
      }
    } catch (e) {
      debugPrint('Lỗi mở File Explorer chọn tệp: $e');
      try {
        return await pickFromGallery();
      } catch (_) {}
    }
    return null;
  }

  /// Chọn ảnh từ Thư viện ảnh (Gallery)
  static Future<File?> pickFromGallery() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked != null) {
        return File(picked.path);
      }
    } catch (e) {
      debugPrint('Lỗi mở thư viện ảnh: $e');
    }
    return null;
  }

  /// Hộp thoại chọn ảnh đa năng: Mở trực tiếp File Explorer duyệt ổ đĩa ngoài, Thư viện, hoặc Nhập đường dẫn
  static Future<File?> pickImageDialog(BuildContext context, {String title = 'Chọn ảnh'}) async {
    // Nếu chạy trên máy tính Desktop (Windows, macOS, Linux), mở ngay hộp thoại File Explorer mặc định của hệ thống
    if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      final diskFile = await pickFileFromDisk();
      if (diskFile != null) return diskFile;
    }

    if (!context.mounted) return null;

    // Hiển thị menu cho phép chọn giữa duyệt File ổ đĩa ngoài hoặc thư viện ảnh
    return await showModalBottomSheet<File?>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  const Icon(Icons.drive_folder_upload, color: Color(0xFF00796B)),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.folder_open, color: Colors.amber, size: 28),
              title: const Text('Duyệt file từ ổ đĩa máy tính / Ổ cứng ngoài', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Mở File Explorer duyệt ổ C:, D:, E:, USB...'),
              onTap: () async {
                final file = await pickFileFromDisk();
                if (ctx.mounted) Navigator.pop(ctx, file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: Colors.teal, size: 28),
              title: const Text('Chọn từ Thư viện ảnh (Gallery)'),
              subtitle: const Text('Mở album ảnh thiết bị'),
              onTap: () async {
                final file = await pickFromGallery();
                if (ctx.mounted) Navigator.pop(ctx, file);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_note, color: Colors.blue, size: 28),
              title: const Text('Nhập/Dán đường dẫn tệp trực tiếp'),
              subtitle: const Text('Ví dụ: C:\\images\\avatar.png'),
              onTap: () async {
                final manualFile = await _showManualPathDialog(context);
                if (ctx.mounted) Navigator.pop(ctx, manualFile);
              },
            ),
          ],
        ),
      ),
    );
  }

  static Future<File?> _showManualPathDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    return await showDialog<File?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nhập đường dẫn file từ ổ đĩa', style: TextStyle(fontSize: 16)),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            hintText: 'Ví dụ: C:\\images\\avatar.png',
            labelText: 'Đường dẫn tệp trên ổ đĩa (*)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('HỦY')),
          ElevatedButton(
            onPressed: () {
              final path = ctrl.text.trim();
              if (path.isNotEmpty) {
                final f = File(path);
                if (f.existsSync()) {
                  Navigator.pop(ctx, f);
                } else {
                  showMessage(context, 'Tệp tin không tồn tại tại đường dẫn này!', isError: true);
                }
              }
            },
            child: const Text('CHỌN TỆP'),
          ),
        ],
      ),
    );
  }
}

