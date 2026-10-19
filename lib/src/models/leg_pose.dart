/// Describes the pose of one leg (hip → knee → ankle → foot).
///
/// All angles are in **degrees**. Zero is the anatomical neutral position
/// (leg hanging straight down).
class LegPose {
  /// Hip flexion/extension. Positive = flexion (leg forward).
  /// Range: –30° (extension) to 120° (flexion).
  final double hipFlexion;

  /// Hip abduction (sideways). Positive = leg moves outward.
  /// Range: –30° (adduction) to 45° (abduction).
  final double hipAbduction;

  /// Hip rotation. Positive = internal rotation.
  /// Range: –45° to 45°.
  final double hipRotation;

  /// Knee flexion. Zero = fully extended, 135° = fully flexed.
  final double kneeFlexion;

  /// Ankle dorsiflexion/plantarflexion.
  /// Positive = dorsiflexion (toes toward shin), Negative = plantarflexion.
  /// Range: –50° to 20°.
  final double ankleFlexion;

  /// Foot eversion/inversion.
  /// Positive = eversion (sole outward), Negative = inversion (sole inward).
  final double footRotation;

  const LegPose({
    this.hipFlexion = 0,
    this.hipAbduction = 0,
    this.hipRotation = 0,
    this.kneeFlexion = 0,
    this.ankleFlexion = 0,
    this.footRotation = 0,
  });

  /// Linearly interpolates between two [LegPose]s.
  static LegPose lerp(LegPose a, LegPose b, double t) {
    return LegPose(
      hipFlexion: a.hipFlexion + (b.hipFlexion - a.hipFlexion) * t,
      hipAbduction: a.hipAbduction + (b.hipAbduction - a.hipAbduction) * t,
      hipRotation: a.hipRotation + (b.hipRotation - a.hipRotation) * t,
      kneeFlexion: a.kneeFlexion + (b.kneeFlexion - a.kneeFlexion) * t,
      ankleFlexion: a.ankleFlexion + (b.ankleFlexion - a.ankleFlexion) * t,
      footRotation: a.footRotation + (b.footRotation - a.footRotation) * t,
    );
  }

  /// Returns a copy with overridden fields.
  LegPose copyWith({
    double? hipFlexion,
    double? hipAbduction,
    double? hipRotation,
    double? kneeFlexion,
    double? ankleFlexion,
    double? footRotation,
  }) {
    return LegPose(
      hipFlexion: hipFlexion ?? this.hipFlexion,
      hipAbduction: hipAbduction ?? this.hipAbduction,
      hipRotation: hipRotation ?? this.hipRotation,
      kneeFlexion: kneeFlexion ?? this.kneeFlexion,
      ankleFlexion: ankleFlexion ?? this.ankleFlexion,
      footRotation: footRotation ?? this.footRotation,
    );
  }

  Map<String, dynamic> toMap() => {
        'hipFlexion': hipFlexion,
        'hipAbduction': hipAbduction,
        'hipRotation': hipRotation,
        'kneeFlexion': kneeFlexion,
        'ankleFlexion': ankleFlexion,
        'footRotation': footRotation,
      };

  factory LegPose.fromMap(Map<String, dynamic> map) => LegPose(
        hipFlexion: (map['hipFlexion'] as num?)?.toDouble() ?? 0.0,
        hipAbduction: (map['hipAbduction'] as num?)?.toDouble() ?? 0.0,
        hipRotation: (map['hipRotation'] as num?)?.toDouble() ?? 0.0,
        kneeFlexion: (map['kneeFlexion'] as num?)?.toDouble() ?? 0.0,
        ankleFlexion: (map['ankleFlexion'] as num?)?.toDouble() ?? 0.0,
        footRotation: (map['footRotation'] as num?)?.toDouble() ?? 0.0,
      );

  @override
  bool operator ==(Object other) =>
      other is LegPose &&
      other.hipFlexion == hipFlexion &&
      other.hipAbduction == hipAbduction &&
      other.hipRotation == hipRotation &&
      other.kneeFlexion == kneeFlexion &&
      other.ankleFlexion == ankleFlexion &&
      other.footRotation == footRotation;

  @override
  int get hashCode => Object.hash(
        hipFlexion,
        hipAbduction,
        hipRotation,
        kneeFlexion,
        ankleFlexion,
        footRotation,
      );

  @override
  String toString() =>
      'LegPose(hipFlexion: $hipFlexion°, kneeFlexion: $kneeFlexion°)';
}
