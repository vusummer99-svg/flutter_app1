class Member {
  final String id;
  final String username;
  final String email;
  final String fullName;
  final String? phoneNumber;
  final String? address;
  final String? avatarUrl;
  final int roleId;
  final String roleName;
  final bool isAdmin;
  final bool isActive;

  Member({
    required this.id,
    required this.username,
    required this.email,
    required this.fullName,
    this.phoneNumber,
    this.address,
    this.avatarUrl,
    required this.roleId,
    required this.roleName,
    required this.isAdmin,
    this.isActive = true,
  });

  factory Member.fromJson(Map<String, dynamic> json) {
    final roleName = json['roleName'] ?? (json['roleId'] == 1 ? 'Admin' : 'Member');
    return Member(
      id: json['id']?.toString() ?? '',
      username: json['username'] ?? '',
      email: json['email'] ?? '',
      fullName: json['fullName'] ?? json['username'] ?? '',
      phoneNumber: json['phoneNumber'],
      address: json['address'],
      avatarUrl: json['avatarUrl'],
      roleId: json['roleId'] ?? 2,
      roleName: roleName,
      isAdmin: json['isAdmin'] == true || json['roleId'] == 1 || roleName.toString().toLowerCase() == 'admin',
      isActive: json['isActive'] ?? true,
    );
  }

  factory Member.fromMap(Map<String, dynamic> map) => Member.fromJson(map);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'username': username,
      'email': email,
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'address': address,
      'avatarUrl': avatarUrl,
      'roleId': roleId,
      'roleName': roleName,
      'isAdmin': isAdmin ? 1 : 0,
      'isActive': isActive ? 1 : 0,
    };
  }
}
