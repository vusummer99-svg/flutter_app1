import 'package:flutter/material.dart';
import 'member.dart';
import 'member_repository.dart';
import 'health_profile.dart';
import 'health_repository.dart';
import 'helper.dart';
import 'session_helper.dart';
import 'config/api_constants.dart';

class ProfilePage extends StatefulWidget {
  final String title;
  const ProfilePage({super.key, required this.title});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Member? _member;
  HealthProfile? _health;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final m = await MemberRepository.getProfile();
    final h = await HealthRepository.getHealthProfile();
    if (mounted) {
      setState(() {
        _member = m;
        _health = h;
        _isLoading = false;
      });
    }
  }

  Future<void> _pickAvatarFromDisk() async {
    final file = await Helper.pickFileFromDisk();
    if (file != null && _member != null) {
      if (mounted) showMessage(context, 'Đang tải ảnh lên hệ thống...');
      final uploadedUrl = await MemberRepository.uploadAvatar(file);
      final finalAvatarUrl = uploadedUrl ?? file.path;

      final res = await MemberRepository.updateProfile(
        fullName: _member!.fullName,
        phone: _member!.phoneNumber,
        address: _member!.address,
        avatarUrl: finalAvatarUrl,
      );
      if (res.success && mounted) {
        await SessionHelper.saveAvatar(finalAvatarUrl);
        showMessage(context, '✓ Đã cập nhật ảnh đại diện thành công!');
        _loadData();
      } else if (mounted) {
        showMessage(context, 'Lỗi cập nhật ảnh: ${res.message}', isError: true);
      }
    }
  }

  void _showAvatarOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Icon(Icons.camera_alt, color: Color(0xFF00796B)),
                  SizedBox(width: 8),
                  Text('Chọn ảnh đại diện', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.folder_special, color: Colors.amber, size: 28),
              title: const Text('Chọn ảnh từ thư mục', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Xem ảnh đồng bộ từ thư mục máy chủ hoặc chọn tệp thiết bị'),
              onTap: () {
                Navigator.pop(ctx);
                _showSyncedFolderSheet();
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera, color: Colors.teal, size: 28),
              title: const Text('Chụp ảnh', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Mở camera laptop để chụp và cập nhật avatar'),
              onTap: () async {
                Navigator.pop(ctx);
                await Navigator.pushNamed(context, '/camera');
                _loadData();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showSyncedFolderSheet() async {
    final selectedResult = await showModalBottomSheet<dynamic>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SyncedFolderModal(
        onPickFromDisk: () => Navigator.pop(ctx, 'pick_disk'),
        onSelectImage: (item) => Navigator.pop(ctx, item),
      ),
    );

    if (!mounted) return;

    if (selectedResult == 'pick_disk') {
      _pickAvatarFromDisk();
    } else if (selectedResult is Map<String, dynamic> && _member != null) {
      final rawUrl = selectedResult['url'] as String? ?? '';
      final fileName = selectedResult['fileName'] as String? ?? 'photo.jpg';

      showMessage(context, 'Đang cập nhật ảnh đại diện...');
      final res = await MemberRepository.updateProfile(
        fullName: _member!.fullName,
        phone: _member!.phoneNumber,
        address: _member!.address,
        avatarUrl: rawUrl,
      );
      if (res.success && mounted) {
        await SessionHelper.saveAvatar(rawUrl);
        showMessage(context, '✓ Đã cập nhật ảnh đại diện: $fileName');
        _loadData();
      } else if (mounted) {
        showMessage(context, 'Lỗi cập nhật ảnh: ${res.message}', isError: true);
      }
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
            icon: const Icon(Icons.refresh),
            tooltip: 'Tải lại hồ sơ',
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _member == null
              ? const Center(child: Text('Chưa có thông tin hồ sơ hoặc chưa đăng nhập.'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // User Info Card with Avatar Camera Badge
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  // Interactive Avatar with Camera Button
                                  GestureDetector(
                                    onTap: _showAvatarOptions,
                                    child: Stack(
                                      children: [
                                        CircleAvatar(
                                          radius: 34,
                                          backgroundColor: primaryColor,
                                          backgroundImage: (_member!.avatarUrl != null && _member!.avatarUrl!.trim().isNotEmpty)
                                              ? NetworkImage(ApiConstants.resolveImageUrl(_member!.avatarUrl)) as ImageProvider
                                              : null,
                                          onBackgroundImageError: (_member!.avatarUrl != null && _member!.avatarUrl!.trim().isNotEmpty) ? (_, __) {} : null,
                                          child: (_member!.avatarUrl == null || _member!.avatarUrl!.trim().isEmpty)
                                              ? const Icon(Icons.person, color: Colors.white, size: 40)
                                              : null,
                                        ),
                                        Positioned(
                                          bottom: 0,
                                          right: 0,
                                          child: Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: Colors.amber,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(Icons.camera_alt, size: 14, color: Colors.black87),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(_member!.fullName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                        const SizedBox(height: 4),
                                        Text(_member!.email, style: const TextStyle(color: Colors.grey)),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Chip(
                                              label: Text(_member!.roleName, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                                              backgroundColor: _member!.isAdmin ? Colors.deepPurple : primaryColor,
                                              padding: EdgeInsets.zero,
                                            ),
                                            const SizedBox(width: 8),
                                            InkWell(
                                              onTap: _showAvatarOptions,
                                              child: Text(
                                                'Đổi ảnh đại diện',
                                                style: TextStyle(color: Colors.teal.shade700, fontSize: 12, decoration: TextDecoration.underline),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 24),
                              Table(
                                children: [
                                  TableRow(children: [
                                    const Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Text('Tài khoản', style: TextStyle(fontWeight: FontWeight.bold))),
                                    Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(_member!.username)),
                                  ]),
                                  TableRow(children: [
                                    const Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Text('Số điện thoại', style: TextStyle(fontWeight: FontWeight.bold))),
                                    Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(_member!.phoneNumber ?? 'Chưa cập nhật')),
                                  ]),
                                  TableRow(children: [
                                    const Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Text('Địa chỉ', style: TextStyle(fontWeight: FontWeight.bold))),
                                    Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(_member!.address ?? 'Chưa cập nhật')),
                                  ]),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Health Profile Card
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.favorite, color: Colors.red),
                                      SizedBox(width: 8),
                                      Text('Hồ sơ sức khỏe cá nhân', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit, color: primaryColor),
                                    onPressed: _onEditHealth,
                                  ),
                                ],
                              ),
                              const Divider(),
                              Table(
                                children: [
                                  TableRow(children: [
                                    const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Chiều cao')),
                                    Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('${_health?.height ?? '--'} cm', style: const TextStyle(fontWeight: FontWeight.bold))),
                                  ]),
                                  TableRow(children: [
                                    const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Cân nặng')),
                                    Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('${_health?.weight ?? '--'} kg', style: const TextStyle(fontWeight: FontWeight.bold))),
                                  ]),
                                  TableRow(children: [
                                    const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Chỉ số BMI')),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      child: Text(
                                        _health?.bmi != null ? '${_health!.bmi!.toStringAsFixed(1)} (${_health?.bmiCategory ?? ''})' : '--',
                                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                                      ),
                                    ),
                                  ]),
                                  TableRow(children: [
                                    const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Huyết áp')),
                                    Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(_health?.bloodPressure ?? '--', style: const TextStyle(fontWeight: FontWeight.bold))),
                                  ]),
                                  TableRow(children: [
                                    const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Nhịp tim')),
                                    Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text('${_health?.heartRate ?? '--'} bpm', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red))),
                                  ]),
                                  TableRow(children: [
                                    const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Ghi chú')),
                                    Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(_health?.healthNotes ?? 'Bình thường')),
                                  ]),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Tiện ích mở rộng: Bản đồ Polyline
                      Card(
                        elevation: 1.5,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.map, color: Color(0xFF00A86B)),
                              title: const Text('Bản đồ Dẫn đường & Tuyến đường Polyline', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              subtitle: const Text('Dẫn đường tương tác đến tiệm thuốc & tùy chọn 2 điểm', style: TextStyle(fontSize: 12)),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.pushNamed(context, '/map'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Change Password button
                      OutlinedButton.icon(
                        onPressed: _onChangePassword,
                        icon: const Icon(Icons.lock_reset),
                        label: const Text('ĐỔI MẬT KHẨU'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Logout button
                      ElevatedButton.icon(
                        onPressed: () async {
                          await MemberRepository.logout();
                          if (mounted) {
                            showMessage(context, 'Đã đăng xuất!');
                            Navigator.pop(context);
                          }
                        },
                        icon: const Icon(Icons.logout),
                        label: const Text('ĐĂNG XUẤT TÀI KHOẢN'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  void _onChangePassword() async {
    final oldPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đổi mật khẩu'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: oldPassCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Mật khẩu hiện tại *')),
            const SizedBox(height: 8),
            TextField(controller: newPassCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Mật khẩu mới *')),
            const SizedBox(height: 8),
            TextField(controller: confirmPassCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Xác nhận mật khẩu mới *')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('HỦY')),
          ElevatedButton(
            onPressed: () {
              if (oldPassCtrl.text.isEmpty || newPassCtrl.text.isEmpty) {
                showMessage(ctx, 'Vui lòng nhập đầy đủ các trường!', isError: true);
                return;
              }
              if (newPassCtrl.text != confirmPassCtrl.text) {
                showMessage(ctx, 'Mật khẩu xác nhận không khớp!', isError: true);
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('LƯU'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final res = await MemberRepository.changePassword(oldPassCtrl.text.trim(), newPassCtrl.text.trim());
      if (mounted) {
        showMessage(context, res.message, isError: !res.success);
      }
    }
  }

  void _onEditHealth() async {
    final hCtrl = TextEditingController(text: _health?.height?.toString() ?? '');
    final wCtrl = TextEditingController(text: _health?.weight?.toString() ?? '');
    final bpCtrl = TextEditingController(text: _health?.bloodPressure ?? '');
    final hrCtrl = TextEditingController(text: _health?.heartRate?.toString() ?? '');
    final noteCtrl = TextEditingController(text: _health?.healthNotes ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cập nhật chỉ số sức khỏe'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: hCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Chiều cao (cm)')),
              TextField(controller: wCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cân nặng (kg)')),
              TextField(controller: bpCtrl, decoration: const InputDecoration(labelText: 'Huyết áp (vd: 120/80)')),
              TextField(controller: hrCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nhịp tim (nhịp/phút)')),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Ghi chú sức khỏe')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('HỦY')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('LƯU')),
        ],
      ),
    );

    if (ok == true) {
      final success = await HealthRepository.updateHealthProfile(
        height: double.tryParse(hCtrl.text.trim()),
        weight: double.tryParse(wCtrl.text.trim()),
        bloodPressure: bpCtrl.text.trim(),
        heartRate: int.tryParse(hrCtrl.text.trim()),
        healthNotes: noteCtrl.text.trim(),
      );
      if (success && mounted) {
        showMessage(context, 'Cập nhật hồ sơ sức khỏe thành công!');
        _loadData();
      }
    }
  }
}

class _SyncedFolderModal extends StatefulWidget {
  final VoidCallback onPickFromDisk;
  final ValueChanged<Map<String, dynamic>> onSelectImage;

  const _SyncedFolderModal({
    required this.onPickFromDisk,
    required this.onSelectImage,
  });

  @override
  State<_SyncedFolderModal> createState() => _SyncedFolderModalState();
}

class _SyncedFolderModalState extends State<_SyncedFolderModal> {
  late Future<List<Map<String, dynamic>>> _imagesFuture;
  String _capDirectory = 'máy chủ';

  @override
  void initState() {
    super.initState();
    _imagesFuture = _fetchImages();
  }

  Future<List<Map<String, dynamic>>> _fetchImages() async {
    final info = await MemberRepository.getCapturedLaptopImagesInfo();
    final dir = (info['capDirectory'] ?? '').toString().trim();
    if (mounted && dir.isNotEmpty) {
      setState(() => _capDirectory = dir);
    }
    return List<Map<String, dynamic>>.from(info['items'] as List);
  }

  void _reload() {
    setState(() {
      _imagesFuture = _fetchImages();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              child: Row(
                children: [
                  const Icon(Icons.folder_shared, color: Color(0xFF00796B), size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Thư mục ảnh Laptop ($_capDirectory)',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const Text(
                          'Đồng bộ ảnh chụp webcam từ laptop về điện thoại',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Color(0xFF00796B)),
                    tooltip: 'Làm mới',
                    onPressed: _reload,
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.drive_folder_upload, size: 18),
                      label: const Text('Duyệt ảnh khác từ máy (Gallery / File)', style: TextStyle(fontSize: 12)),
                      onPressed: widget.onPickFromDisk,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF00796B),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 16),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _imagesFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('Lỗi tải danh sách ảnh: ${snapshot.error}', style: const TextStyle(color: Colors.red)),
                    );
                  }
                  final images = snapshot.data ?? [];
                  if (images.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.photo_library_outlined, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text(
                              'Chưa có ảnh nào trong thư mục $_capDirectory',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Hãy mở webcam để chụp ảnh chân dung sắc nét của bạn!',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey, fontSize: 13),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                Navigator.pushNamed(context, '/camera');
                              },
                              icon: const Icon(Icons.camera_alt),
                              label: const Text('Chụp ảnh từ Webcam ngay'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF00796B),
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return GridView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.all(12),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.85,
                    ),
                    itemCount: images.length,
                    itemBuilder: (context, index) {
                      final item = images[index];
                      final rawUrl = item['url'] as String? ?? '';
                      final fullImageUrl = ApiConstants.resolveImageUrl(rawUrl);
                      final fileName = item['fileName'] as String? ?? 'photo.jpg';
                      final timestamp = item['timestamp'] as String? ?? '';

                      return InkWell(
                        onTap: () => widget.onSelectImage(item),
                        borderRadius: BorderRadius.circular(10),
                        child: Card(
                          elevation: 2,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: Colors.teal.shade100),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: Image.network(
                                  fullImageUrl,
                                  fit: BoxFit.cover,
                                  loadingBuilder: (context, child, progress) {
                                    if (progress == null) return child;
                                    return Container(
                                      color: Colors.grey.shade100,
                                      child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                    );
                                  },
                                  errorBuilder: (context, error, stackTrace) => Container(
                                    color: Colors.grey.shade200,
                                    child: const Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.broken_image, color: Colors.grey),
                                        SizedBox(height: 4),
                                        Text('Lỗi nạp ảnh', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                color: Colors.teal.shade50,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      fileName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        const Icon(Icons.access_time, size: 10, color: Colors.teal),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            timestamp,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 10, color: Colors.teal.shade800),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
