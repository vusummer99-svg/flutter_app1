import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'member_repository.dart';
import 'session_helper.dart';

class CameraPage extends StatefulWidget {
  final String title;
  const CameraPage({super.key, this.title = 'Chụp ảnh'});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  bool _isRunning = false;
  double _fps = 0.0;

  String get _serverBase {
    if (kIsWeb) return 'http://localhost:5005';
    try {
      if (Platform.isAndroid) return 'http://10.0.2.2:5005';
    } catch (_) {}
    return 'http://localhost:5005';
  }

  Uint8List? _currentFrame;
  Timer? _frameTimer;
  Timer? _statusTimer;
  bool _isFetchingFrame = false;
  bool _isCapturing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startCamera();
    });
  }

  Future<void> _startCamera() async {
    try {
      final res = await http.post(Uri.parse('$_serverBase/start')).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        if (mounted) {
          setState(() {
            _isRunning = true;
          });
        }
        _startStreaming();
        _startStatusPoller();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Không thể bật webcam (mã ${res.statusCode})')),
          );
        }
      }
    } catch (_) {
      // Server might already be running, still try streaming
      if (mounted) {
        setState(() {
          _isRunning = true;
        });
      }
      _startStreaming();
      _startStatusPoller();
    }
  }

  void _startStreaming() {
    _frameTimer?.cancel();
    _frameTimer = Timer.periodic(const Duration(milliseconds: 66), (_) async {
      if (!_isRunning || _isFetchingFrame || !mounted) return;
      _isFetchingFrame = true;
      try {
        final res = await http.get(Uri.parse('$_serverBase/live.jpg?t=${DateTime.now().millisecondsSinceEpoch}')).timeout(const Duration(seconds: 2));
        if (res.statusCode == 200 && mounted) {
          setState(() {
            _currentFrame = res.bodyBytes;
          });
        }
      } catch (_) {}
      _isFetchingFrame = false;
    });
  }

  void _startStatusPoller() {
    _statusTimer?.cancel();
    _statusTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (!_isRunning || !mounted) return;
      try {
        final res = await http.get(Uri.parse('$_serverBase/status')).timeout(const Duration(seconds: 2));
        if (res.statusCode == 200 && mounted) {
          final data = jsonDecode(res.body);
          setState(() {
            _fps = (data['fps'] as num?)?.toDouble() ?? 30.0;
          });
        }
      } catch (_) {}
    });
  }

  Future<void> _stopCamera() async {
    _frameTimer?.cancel();
    _frameTimer = null;
    _statusTimer?.cancel();
    _statusTimer = null;
    try {
      await http.post(Uri.parse('$_serverBase/stop')).timeout(const Duration(seconds: 3));
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isRunning = false;
        _currentFrame = null;
      });
    }
  }

  Future<void> _capturePhoto() async {
    if (_isCapturing) return;

    _frameTimer?.cancel();
    _frameTimer = null;
    setState(() => _isCapturing = true);

    try {
      final res = await http.post(Uri.parse('$_serverBase/capture')).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final driveEPath = data['driveEPath'] ?? '';
        final imgUrl = (data['url'] ?? '') as String;

        // Auto update profile avatar and session
        try {
          final member = await MemberRepository.getProfile();
          if (member != null && imgUrl.isNotEmpty) {
            await MemberRepository.updateProfile(
              fullName: member.fullName,
              phone: member.phoneNumber,
              address: member.address,
              avatarUrl: imgUrl,
            );
            await SessionHelper.saveAvatar(imgUrl);
          }
        } catch (_) {}

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF004D40),
              behavior: SnackBarBehavior.floating,
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.greenAccent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Chụp ảnh thành công!', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text('Đã lưu tại $driveEPath & Cập nhật Avatar', style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Lỗi khi chụp ảnh: mã ${res.statusCode}')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể chụp ảnh: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
        if (_isRunning) {
          _startStreaming();
        }
      }
    }
  }

  @override
  void dispose() {
    _frameTimer?.cancel();
    _statusTimer?.cancel();
    if (_isRunning) {
      _stopCamera();
    }
    super.dispose();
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
            tooltip: 'Kết nối lại webcam',
            onPressed: () {
              _startCamera();
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Live Camera Screen Container
            Container(
              height: 380,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 8, offset: const Offset(0, 4)),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_isRunning && _currentFrame != null)
                    Image.memory(
                      _currentFrame!,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                    )
                  else if (_isRunning)
                    const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(color: Colors.tealAccent),
                          SizedBox(height: 12),
                          Text('Đang nạp luồng hình ảnh webcam...', style: TextStyle(color: Colors.white70)),
                        ],
                      ),
                    )
                  else
                    const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.videocam_off, size: 54, color: Colors.white54),
                          SizedBox(height: 10),
                          Text('Webcam đang tắt', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                          SizedBox(height: 4),
                          Text('Nhấn nút "BẬT CAMERA" bên dưới để kích hoạt', style: TextStyle(color: Colors.white60, fontSize: 12)),
                        ],
                      ),
                    ),

                  // Overlay Badge: LIVE & FPS
                  if (_isRunning)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            Text('TRỰC TIẾP | ${_fps.toStringAsFixed(0)} FPS', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Control Buttons: BẬT / TẮT CAMERA
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isRunning ? null : _startCamera,
                    icon: const Icon(Icons.videocam, size: 20),
                    label: const Text('BẬT CAMERA', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isRunning ? _stopCamera : null,
                    icon: const Icon(Icons.videocam_off, size: 20),
                    label: const Text('TẮT CAMERA', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Capture Photo Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: (_isRunning && !_isCapturing) ? _capturePhoto : null,
                icon: _isCapturing
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.camera_alt, size: 22),
                label: Text(
                  _isCapturing ? 'ĐANG CHỤP ẢNH...' : 'CHỤP ẢNH',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF004D40),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
