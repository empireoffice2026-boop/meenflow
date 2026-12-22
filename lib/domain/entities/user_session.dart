class UserSession {
  final String userId;
  final String tenantId;
  final String businessName;
  final String email;
  final String role;

  const UserSession({
    required this.userId,
    required this.tenantId,
    required this.businessName,
    required this.email,
    required this.role,
  });

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'tenantId': tenantId,
        'businessName': businessName,
        'email': email,
        'role': role,
      };

  factory UserSession.fromJson(Map<String, dynamic> json) => UserSession(
        userId: json['userId'] as String,
        tenantId: json['tenantId'] as String,
        businessName: json['businessName'] as String,
        email: json['email'] as String,
        role: json['role'] as String,
      );
}
