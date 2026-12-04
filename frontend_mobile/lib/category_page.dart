import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'category.dart';
import 'category_repository.dart';
import 'helper.dart';

class CategoryPage extends StatefulWidget {
  final String title;
  const CategoryPage({super.key, required this.title});

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  List<Category> _categories = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);
    final data = await CategoryRepository.getCategories();
    if (mounted) {
      setState(() {
        _categories = data;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF00796B);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Thêm danh mục',
            onPressed: () => _showAddEditDialog(),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _categories.isEmpty
              ? const Center(child: Text('Chưa có danh mục nào.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final item = _categories[idx];
                    return Card(
                      elevation: 1,
                      child: ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: item.icon != null && item.icon!.isNotEmpty
                                ? CachedNetworkImage(imageUrl: item.icon!, fit: BoxFit.cover, errorWidget: (_, __, ___) => const Icon(Icons.category))
                                : const Icon(Icons.category, color: primaryColor),
                          ),
                        ),
                        title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(item.description ?? 'Không có mô tả', maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                              onPressed: () => _showAddEditDialog(category: item),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                              onPressed: () => _onDelete(item),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  void _showAddEditDialog({Category? category}) {
    final isEdit = category != null;
    final nameCtrl = TextEditingController(text: category?.name ?? '');
    final descCtrl = TextEditingController(text: category?.description ?? '');
    final orderCtrl = TextEditingController(text: '0');
    File? selectedImage;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Sửa danh mục' : 'Thêm danh mục mới'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên danh mục *')),
                const SizedBox(height: 8),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Mô tả')),
                const SizedBox(height: 8),
                TextField(controller: orderCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Thứ tự hiển thị')),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (selectedImage != null)
                      ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.file(selectedImage!, width: 48, height: 48, fit: BoxFit.cover))
                    else if (category?.icon != null && category!.icon!.isNotEmpty)
                      ClipRRect(borderRadius: BorderRadius.circular(6), child: CachedNetworkImage(imageUrl: category.icon!, width: 48, height: 48, fit: BoxFit.cover)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await Helper.pickImageDialog(context, title: 'Chọn ảnh danh mục từ ổ đĩa');
                          if (picked != null) {
                            setDialogState(() => selectedImage = picked);
                          }
                        },
                        icon: const Icon(Icons.drive_folder_upload, color: Color(0xFF00796B)),
                        label: Text(
                          selectedImage != null ? 'Đã chọn: ${selectedImage!.path.split(Platform.pathSeparator).last}' : 'Chọn file ảnh từ ổ đĩa...',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('HỦY')),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) {
                  showMessage(ctx, 'Vui lòng nhập tên danh mục!', isError: true);
                  return;
                }
                final desc = descCtrl.text.trim();
                final order = int.tryParse(orderCtrl.text.trim()) ?? 0;

                Map<String, dynamic> result;
                if (isEdit) {
                  result = await CategoryRepository.updateCategory(category.id, name, desc, order, imageFile: selectedImage);
                } else {
                  result = await CategoryRepository.addCategory(name, desc, order, imageFile: selectedImage);
                }

                if (result['success'] == true) {
                  Navigator.pop(ctx);
                  showMessage(context, result['message']);
                  _loadCategories();
                } else {
                  showMessage(ctx, result['message'], isError: true);
                }
              },
              child: const Text('LƯU'),
            ),
          ],
        ),
      ),
    );
  }

  void _onDelete(Category cat) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa danh mục'),
        content: Text('Bạn có chắc muốn xóa danh mục "${cat.name}"? Hệ thống sẽ kiểm tra xem danh mục có sản phẩm hay không.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('HỦY')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('XÓA'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final res = await CategoryRepository.deleteCategory(cat.id);
      if (mounted) {
        if (res['success'] == true) {
          showMessage(context, res['message']);
          _loadCategories();
        } else {
          // Báo lỗi nếu danh mục có sản phẩm (chuẩn theo yêu cầu)
          showMessage(context, res['message'], isError: true);
        }
      }
    }
  }
}
