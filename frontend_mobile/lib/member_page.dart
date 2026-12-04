import 'package:flutter/material.dart';
import 'member.dart';
import 'member_repository.dart';
import 'role.dart';
import 'helper.dart';

class MemberPage extends StatefulWidget {
  final String title;
  const MemberPage({super.key, required this.title});

  @override
  State<MemberPage> createState() => _MemberPageState();
}

class _MemberPageState extends State<MemberPage> {
  List<Member> _members = [];
  bool _isLoading = false;
  final TextEditingController _searchController = TextEditingController();

  final List<Role> _roles = [
    Role(id: 1, name: 'Admin (Quản trị viên)'),
    Role(id: 2, name: 'Member (Khách hàng)'),
  ];

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    setState(() => _isLoading = true);
    final data = await MemberRepository.getMembers(
      search: _searchController.text.trim(),
      pageSize: 100,
    );
    if (mounted) {
      setState(() {
        _members = data;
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
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadMembers),
        ],
      ),
      body: Column(
        children: [
          // Search box
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Tìm theo tên, email, tài khoản...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    _loadMembers();
                  },
                ),
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onSubmitted: (_) => _loadMembers(),
            ),
          ),

          // Member table
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _members.isEmpty
                    ? const Center(child: Text('Không tìm thấy thành viên nào.'))
                    : SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columns: const [
                              DataColumn(label: Text('Id', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Email', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Họ và tên', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Vai trò', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Thao tác', style: TextStyle(fontWeight: FontWeight.bold))),
                            ],
                            rows: _members.map((member) {
                              return DataRow(
                                cells: [
                                  DataCell(Text(member.id)),
                                  DataCell(Text(member.email)),
                                  DataCell(Text(member.fullName)),
                                  DataCell(
                                    Chip(
                                      label: Text(member.roleName, style: const TextStyle(fontSize: 10, color: Colors.white)),
                                      backgroundColor: member.isAdmin ? Colors.deepPurple : primaryColor,
                                      padding: EdgeInsets.zero,
                                    ),
                                  ),
                                  DataCell(
                                    Row(
                                      children: [
                                        ElevatedButton.icon(
                                          onPressed: () => _onToggleStatus(member),
                                          icon: Icon(member.isActive ? Icons.lock : Icons.lock_open, size: 14),
                                          label: Text(member.isActive ? 'Khóa' : 'Mở'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: member.isActive ? Colors.orange : Colors.green,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        ElevatedButton.icon(
                                          onPressed: () => _onRole(member),
                                          icon: const Icon(Icons.security, size: 14),
                                          label: const Text('Quyền'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: primaryColor,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  void _onToggleStatus(Member member) async {
    final success = await MemberRepository.toggleStatus(member.id);
    if (!mounted) return;
    if (success) {
      showMessage(context, 'Đã ${member.isActive ? "khóa" : "mở khóa"} tài khoản ${member.fullName}!');
      _loadMembers();
    } else {
      showMessage(context, 'Không thể cập nhật trạng thái tài khoản (kiểm tra quyền Admin hoặc kết nối server)!', isError: true);
    }
  }

  void _onRole(Member member) async {
    int selectedRoleId = member.roleId;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Phân quyền: ${member.fullName}'),
          content: DropdownButtonFormField<int>(
            value: selectedRoleId,
            items: _roles.map((r) => DropdownMenuItem(value: r.id, child: Text(r.name))).toList(),
            onChanged: (val) => setDialogState(() => selectedRoleId = val!),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('HỦY')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('XÁC NHẬN')),
          ],
        ),
      ),
    );

    if (ok == true) {
      final success = await MemberRepository.updateRole(member.id, selectedRoleId);
      if (!mounted) return;
      if (success) {
        showMessage(context, 'Cập nhật vai trò thành công!');
        _loadMembers();
      } else {
        showMessage(context, 'Không thể cập nhật vai trò (kiểm tra quyền Admin hoặc kết nối server)!', isError: true);
      }
    }
  }
}
