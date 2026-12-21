class AdminAccount {
  const AdminAccount({
    required this.id,
    required this.email,
    required this.role,
    this.isOwner = false,
    this.createdAt,
    this.lastSignInAt,
  });

  final String id;
  final String email;
  final String role;
  final bool isOwner;
  final DateTime? createdAt;
  final DateTime? lastSignInAt;

  bool get isAdmin => role == 'admin';

  factory AdminAccount.fromJson(Map<String, dynamic> json) => AdminAccount(
    id: json['id'] as String,
    email: json['email'] as String? ?? '',
    role: json['role'] as String? ?? 'user',
    isOwner: json['isOwner'] == true,
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    lastSignInAt: DateTime.tryParse(json['lastSignInAt'] as String? ?? ''),
  );
}
