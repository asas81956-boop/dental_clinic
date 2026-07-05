class AppUser {
  final String authId;
  final String? doctorId;
  final String email;
  final String fullName;
  final String clinicName;
  final bool isAdmin;
  final bool isApproved;
  final bool isActive;
  final String role; // ← جديد: 'admin' أو 'doctor'

  const AppUser({
    required this.authId,
    this.doctorId,
    required this.email,
    required this.fullName,
    required this.clinicName,
    required this.isAdmin,
    required this.isApproved,
    required this.isActive,
    this.role = 'doctor', // ← افتراضي doctor
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      authId: json['auth_id'] ?? '',
      doctorId: json['id']?.toString(),
      email: json['email'] ?? '',
      fullName: json['full_name'] ?? '',
      clinicName: json['clinic_name'] ?? '',
      isAdmin: json['role'] == 'admin' || json['is_admin'] == true,
      isApproved: json['is_approved'] ?? false,
      isActive: json['is_active'] ?? false,
      role: json['role'] ?? 'doctor', // ← من قاعدة البيانات
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'auth_id': authId,
      'id': doctorId,
      'email': email,
      'full_name': fullName,
      'clinic_name': clinicName,
      'is_admin': isAdmin,
      'is_approved': isApproved,
      'is_active': isActive,
      'role': role,
    };
  }

  AppUser copyWith({
    String? authId,
    String? doctorId,
    String? email,
    String? fullName,
    String? clinicName,
    bool? isAdmin,
    bool? isApproved,
    bool? isActive,
    String? role,
  }) {
    return AppUser(
      authId: authId ?? this.authId,
      doctorId: doctorId ?? this.doctorId,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      clinicName: clinicName ?? this.clinicName,
      isAdmin: isAdmin ?? this.isAdmin,
      isApproved: isApproved ?? this.isApproved,
      isActive: isActive ?? this.isActive,
      role: role ?? this.role,
    );
  }
}
