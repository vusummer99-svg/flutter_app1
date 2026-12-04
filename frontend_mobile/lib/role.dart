class Role {
  final int id;
  final String name;

  Role({required this.id, required this.name});

  factory Role.fromMap(Map<String, dynamic> map) {
    return Role(
      id: map['id'] ?? 0,
      name: map['name'] ?? '',
    );
  }
}
