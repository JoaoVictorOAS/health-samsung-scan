class CloudAccount {
  const CloudAccount({required this.email, this.displayName});

  final String email;
  final String? displayName;

  String get preferredLabel {
    if (displayName != null && displayName!.trim().isNotEmpty) {
      return '${displayName!.trim()} ($email)';
    }
    return email;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is CloudAccount &&
        other.email == email &&
        other.displayName == displayName;
  }

  @override
  int get hashCode => Object.hash(email, displayName);
}
