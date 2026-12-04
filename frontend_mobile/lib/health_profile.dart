class HealthProfile {
  final int id;
  final double? height;
  final double? weight;
  final String? bloodType;
  final String? bloodPressure;
  final int? heartRate;
  final String? healthNotes;
  final double? bmi;
  final String? bmiCategory;

  HealthProfile({
    required this.id,
    this.height,
    this.weight,
    this.bloodType,
    this.bloodPressure,
    this.heartRate,
    this.healthNotes,
    this.bmi,
    this.bmiCategory,
  });

  factory HealthProfile.fromJson(Map<String, dynamic> json) {
    return HealthProfile(
      id: json['id'] ?? 0,
      height: json['height'] != null ? (json['height'] as num).toDouble() : null,
      weight: json['weight'] != null ? (json['weight'] as num).toDouble() : null,
      bloodType: json['bloodType'],
      bloodPressure: json['bloodPressure'],
      heartRate: json['heartRate'],
      healthNotes: json['healthNotes'],
      bmi: json['bmi'] != null ? (json['bmi'] as num).toDouble() : null,
      bmiCategory: json['bmiCategory'],
    );
  }
}
