class ChildProfile {
  ChildProfile({
    required this.id,
    required this.userId,
    required this.firstName,
    required this.lastName,
    required this.birthDate,
    this.gender,
  });

  /// Profil kaydının kimliği
  final String id;

  /// Çocuğun kullanıcı kimliği — X-Subject-Id başlığında kullanılır
  final String userId;
  final String firstName;
  final String lastName;
  final DateTime birthDate;
  final String? gender;

  String get fullName => '$firstName $lastName'.trim();

  int get ageYears {
    final now = DateTime.now();
    var a = now.year - birthDate.year;
    if (now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day)) a--;
    return a;
  }

  factory ChildProfile.fromJson(Map<String, dynamic> j) => ChildProfile(
        id: j['id'] as String,
        userId: (j['user_id'] ?? j['id']) as String,
        firstName: j['first_name'] as String,
        lastName: j['last_name'] as String,
        birthDate: DateTime.parse(j['birth_date'] as String),
        gender: j['gender'] as String?,
      );
}
