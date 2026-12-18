class CloudAccount {
  const CloudAccount({
    required this.email,
    this.displayName,
    this.hasDrivePermission = true,
  });

  final String email;
  final String? displayName;
  final bool hasDrivePermission;

  String get preferredLabel {
    final trimmedName = displayName?.trim() ?? '';
    final trimmedEmail = email.trim();
    if (trimmedName.isNotEmpty && trimmedEmail.isNotEmpty) {
      return '$trimmedName ($trimmedEmail)';
    }
    if (trimmedName.isNotEmpty) {
      return trimmedName;
    }
    if (trimmedEmail.isNotEmpty) {
      return trimmedEmail;
    }
    return 'Conta Google conectada';
  }

  CloudAccount copyWith({
    String? email,
    String? displayName,
    bool? hasDrivePermission,
  }) {
    return CloudAccount(
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      hasDrivePermission: hasDrivePermission ?? this.hasDrivePermission,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'email': email,
      if (displayName != null) 'display_name': displayName,
    };
  }

  static CloudAccount? fromJson(
    Map<String, Object?> json, {
    bool hasDrivePermission = false,
  }) {
    final rawEmail = json['email'];
    final rawDisplayName = json['display_name'];
    final email = rawEmail is String ? rawEmail.trim() : '';
    final displayName =
        rawDisplayName is String && rawDisplayName.trim().isNotEmpty
        ? rawDisplayName.trim()
        : null;

    if (email.isEmpty && displayName == null) {
      return null;
    }

    return CloudAccount(
      email: email,
      displayName: displayName,
      hasDrivePermission: hasDrivePermission,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is CloudAccount &&
        other.email == email &&
        other.displayName == displayName &&
        other.hasDrivePermission == hasDrivePermission;
  }

  @override
  int get hashCode => Object.hash(email, displayName, hasDrivePermission);
}
