import 'package:flutter/material.dart';
import 'member_repository.dart';
import 'helper.dart';

class RegisterPage extends StatefulWidget {
  final String title;
  const RegisterPage({super.key, required this.title});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  String? _error;
  bool _isLoading = false;

  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPassController = TextEditingController();

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _passwordController.dispose();
    _confirmPassController.dispose();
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
            const Icon(Icons.person_add, size: 60, color: primaryColor),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'TẠO TÀI KHOẢN MỚI',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor),
              ),
            ),
            const SizedBox(height: 20),
            TextField(controller: _usernameController, decoration: const InputDecoration(labelText: 'Tên tài khoản *', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _emailController, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email *', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _fullNameController, decoration: const InputDecoration(labelText: 'Họ và tên *', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Số điện thoại', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _addressController, decoration: const InputDecoration(labelText: 'Địa chỉ', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _passwordController, obscureText: true, decoration: const InputDecoration(labelText: 'Mật khẩu *', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _confirmPassController, obscureText: true, decoration: const InputDecoration(labelText: 'Nhập lại mật khẩu *', border: OutlineInputBorder())),
            const SizedBox(height: 14),

            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),

            // Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.cancel),
                    label: const Text('Hủy'),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _onRegister,
                    icon: _isLoading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.check),
                    label: const Text('Đăng ký'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _onRegister() async {
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final fullName = _fullNameController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPass = _confirmPassController.text.trim();

    if (username.isEmpty || email.isEmpty || fullName.isEmpty || password.isEmpty) {
      setState(() => _error = 'Vui lòng điền các trường bắt buộc (*)!');
      return;
    }

    if (password != confirmPass) {
      setState(() => _error = 'Mật khẩu xác nhận không khớp!');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    final res = await MemberRepository.register(
      username: username,
      email: email,
      password: password,
      fullName: fullName,
      phone: _phoneController.text.trim(),
      address: _addressController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res.success) {
      // OTP verification dialog with auto-filled test OTP
      final otp = res.data?.toString();
      _showOtpDialog(email, otp);
    } else {
      setState(() => _error = res.message);
    }
  }

  void _showOtpDialog(String email, [String? initialOtp]) {
    final otpCtrl = TextEditingController(text: initialOtp ?? '');
    String? currentOtp = initialOtp;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.mark_email_read, color: Color(0xFF00796B)),
              SizedBox(width: 8),
              Text('Xác thực OTP Email', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Mã OTP xác thực đã được cấp cho tài khoản: $email'),
                const SizedBox(height: 10),
                if (currentOtp != null && currentOtp!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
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
                            Icon(Icons.verified, color: Colors.green, size: 18),
                            SizedBox(width: 6),
                            Text('Mã OTP để bạn thử nghiệm:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 13)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          currentOtp!,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 4, color: Colors.green),
                        ),
                        const SizedBox(height: 4),
                        const Text('(Hệ thống đã tự động điền sẵn mã OTP bên dưới để bạn test nhanh)', style: TextStyle(fontSize: 11, color: Colors.black54)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Mã OTP (6 chữ số)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.pin),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      final r = await MemberRepository.sendVerificationEmail(email);
                      if (r.success && r.data != null) {
                        setDialogState(() {
                          currentOtp = r.data.toString();
                          otpCtrl.text = currentOtp!;
                        });
                        showMessage(ctx, 'Đã cấp lại mã OTP mới: $currentOtp');
                      } else {
                        showMessage(ctx, r.message, isError: !r.success);
                      }
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('GỬI LẠI MÃ OTP', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('BỎ QUA')),
            ElevatedButton(
              onPressed: () async {
                final r = await MemberRepository.verifyEmailOtp(email, otpCtrl.text.trim());
                if (r.success) {
                  Navigator.pop(ctx);
                  showMessage(context, 'Xác thực tài khoản thành công! Vui lòng đăng nhập.');
                  Navigator.pushReplacementNamed(context, '/login');
                } else {
                  showMessage(ctx, r.message.isNotEmpty ? r.message : 'Mã OTP không đúng!', isError: true);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00796B),
                foregroundColor: Colors.white,
              ),
              child: const Text('XÁC NHẬN'),
            ),
          ],
        ),
      ),
    );
  }
}
