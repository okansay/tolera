class ChildProfile {
  ChildProfile({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.birthDate,
    this.gender,
    this.asthmaType,
  });

  final String id;
  final String firstName;
  final String lastName;
  final DateTime birthDate;
  final String? gender;
  final String? asthmaType;

  String get fullName => '$firstName $lastName'.trim();

  factory ChildProfile.fromJson(Map<String, dynamic> j) => ChildProfile(
        id: j['id'] as String,
        firstName: j['first_name'] as String,
        lastName: j['last_name'] as String,
        birthDate: DateTime.parse(j['birth_date'] as String),
        gender: j['gender'] as String?,
        asthmaType: j['asthma_type'] as String?,
      );
}
