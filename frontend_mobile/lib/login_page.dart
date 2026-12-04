import 'package:flutter/material.dart';
import 'member_repository.dart';
import 'helper.dart';

class LoginPage extends StatefulWidget {
  final String title;
  const LoginPage({super.key, required this.title});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  String? _error;
  bool _isLoading = false;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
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
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.local_hospital, size: 70, color: primaryColor),
            const SizedBox(height: 12),
            const Center(
              child: Text(
                'ĐĂNG NHẬP HỆ THỐNG',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: primaryColor),
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'Email hoặc Tên tài khoản *',
                prefixIcon: Icon(Icons.person),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Mật khẩu *',
                prefixIcon: Icon(Icons.lock),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            // Forgot password link
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _onForgotPassword,
                child: const Text('Quên mật khẩu?'),
              ),
            ),
            const SizedBox(height: 10),

            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),

            // Buttons row (Cancel & Login)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _onCancel,
                    icon: const Icon(Icons.cancel),
                    label: const Text('Hủy'),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _onLogin,
                    icon: _isLoading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.login),
                    label: const Text('Đăng nhập'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Google Login Button
            OutlinedButton.icon(
              onPressed: _onGoogleLogin,
              icon: const Icon(Icons.g_mobiledata, size: 28, color: Colors.red),
              label: const Text('Đăng nhập bằng Google', style: TextStyle(fontWeight: FontWeight.bold)),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10)),
            ),
            const SizedBox(height: 20),

            // Register redirect
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Chưa có tài khoản? '),
                InkWell(
                  onTap: () => Navigator.pushReplacementNamed(context, '/register'),
                  child: const Text('Đăng ký ngay', style: TextStyle(fontWeight: FontWeight.bold, color: primaryColor)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _onCancel() {
    Navigator.pop(context, false);
  }

  void _onLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Vui lòng nhập email và mật khẩu!');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    final result = await MemberRepository.login(email, password);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      Navigator.pop(context, true);
    } else {
      setState(() => _error = result.message);
    }
  }

  void _onGoogleLogin() async {
    final emailCtrl = TextEditingController();
    final nameCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đăng nhập Google'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Google Email')),
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên hiển thị')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('HỦY')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ĐĂNG NHẬP')),
        ],
      ),
    );

    if (ok == true && emailCtrl.text.trim().isNotEmpty) {
      final res = await MemberRepository.googleLogin(emailCtrl.text.trim(), nameCtrl.text.trim(), null);
      if (res.success && mounted) {
        Navigator.pop(context, true);
        showMessage(context, res.message);
      }
    }
  }

  void _onForgotPassword() async {
    final emailCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String? currentOtp;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.lock_reset, color: Color(0xFF00796B)),
              SizedBox(width: 8),
              Text('Quên mật khẩu', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: emailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Email của bạn',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () async {
                    if (emailCtrl.text.trim().isEmpty) {
                      showMessage(ctx, 'Vui lòng nhập email!', isError: true);
                      return;
                    }
                    final r = await MemberRepository.forgotPassword(emailCtrl.text.trim());
                    if (r.success && r.data != null) {
                      setDialogState(() {
                        currentOtp = r.data.toString();
                        otpCtrl.text = currentOtp!;
                      });
                      showMessage(ctx, 'Đã lấy mã OTP: $currentOtp (Đã tự động điền)');
                    } else {
                      showMessage(ctx, r.message.isNotEmpty ? r.message : 'Đã gửi mã OTP đến email!');
                    }
                  },
                  icon: const Icon(Icons.send, size: 16),
                  label: const Text('GỬI MÃ OTP'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00796B),
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                if (currentOtp != null && currentOtp!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.verified, color: Colors.green, size: 16),
                            SizedBox(width: 6),
                            Text('Mã OTP khôi phục mật khẩu:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          currentOtp!,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 4, color: Colors.green),
                        ),
                        const SizedBox(height: 2),
                        const Text('(Hệ thống đã tự động điền sẵn vào ô mã OTP bên dưới)', style: TextStyle(fontSize: 11, color: Colors.black54)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Mã OTP (6 số)',
                    prefixIcon: Icon(Icons.pin),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Mật khẩu mới',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('HỦY')),
            ElevatedButton(
              onPressed: () async {
                final r = await MemberRepository.resetPassword(emailCtrl.text.trim(), otpCtrl.text.trim(), passCtrl.text.trim());
                if (r.success) {
                  Navigator.pop(ctx);
                  showMessage(context, 'Đổi mật khẩu thành công! Vui lòng đăng nhập lại.');
                } else {
                  showMessage(ctx, r.message, isError: true);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00796B),
                foregroundColor: Colors.white,
              ),
              child: const Text('XÁC NHẬN ĐỔI'),
            ),
          ],
        ),
      ),
    );
  }
}
