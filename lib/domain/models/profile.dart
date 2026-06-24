class Profile {
  final String firstName;
  final String lastName;
  final String email;
  final String photoLabel;
  final String title;
  final String location;
  final String avatarUrl;
  final bool publicProfileEnabled;

  const Profile({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.photoLabel,
    required this.title,
    required this.location,
    this.avatarUrl = '',
    required this.publicProfileEnabled,
  });

  String get fullName =>
      [firstName, lastName].where((s) => s.isNotEmpty).join(' ');

  Profile copyWith({
    String? firstName,
    String? lastName,
    String? email,
    String? photoLabel,
    String? title,
    String? location,
    String? avatarUrl,
    bool? publicProfileEnabled,
  }) =>
      Profile(
        firstName: firstName ?? this.firstName,
        lastName: lastName ?? this.lastName,
        email: email ?? this.email,
        photoLabel: photoLabel ?? this.photoLabel,
        title: title ?? this.title,
        location: location ?? this.location,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        publicProfileEnabled:
            publicProfileEnabled ?? this.publicProfileEnabled,
      );
}
