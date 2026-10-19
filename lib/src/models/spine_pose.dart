/// Describes the pose of the spine and neck.
///
/// The spine is split into three segments (lower, mid, upper) so that
/// movement is distributed naturally. All angles are in **degrees**.
/// Zero is the upright anatomical neutral position.
class SpinePose {
  /// Lower spine (lumbar) flexion/extension.
  /// Positive = forward lean, Negative = backward lean.
  /// Range: –30° to 40°.
  final double lowerFlexion;

  /// Lower spine lateral bend. Positive = lean right.
  /// Range: –25° to 25°.
  final double lowerLateralBend;

  /// Lower spine rotation. Positive = rotate right.
  /// Range: –25° to 25°.
  final double lowerRotation;

  /// Mid spine (thoracic) flexion/extension.
  /// Range: –20° to 35°.
  final double midFlexion;

  /// Mid spine lateral bend.
  final double midLateralBend;

  /// Mid spine rotation.
  final double midRotation;

  /// Neck/head flexion/extension.
  /// Positive = forward tilt. Range: –60° to 45°.
  final double neckFlexion;

  /// Neck lateral tilt. Positive = tilt right.
  /// Range: –45° to 45°.
  final double neckLateralBend;

  /// Neck rotation. Positive = turn right.
  /// Range: –70° to 70°.
  final double neckRotation;

  const SpinePose({
    this.lowerFlexion = 0,
    this.lowerLateralBend = 0,
    this.lowerRotation = 0,
    this.midFlexion = 0,
    this.midLateralBend = 0,
    this.midRotation = 0,
    this.neckFlexion = 0,
    this.neckLateralBend = 0,
    this.neckRotation = 0,
  });

  /// Linearly interpolates between two [SpinePose]s.
  static SpinePose lerp(SpinePose a, SpinePose b, double t) {
    return SpinePose(
      lowerFlexion: a.lowerFlexion + (b.lowerFlexion - a.lowerFlexion) * t,
      lowerLateralBend:
          a.lowerLateralBend + (b.lowerLateralBend - a.lowerLateralBend) * t,
      lowerRotation:
          a.lowerRotation + (b.lowerRotation - a.lowerRotation) * t,
      midFlexion: a.midFlexion + (b.midFlexion - a.midFlexion) * t,
      midLateralBend:
          a.midLateralBend + (b.midLateralBend - a.midLateralBend) * t,
      midRotation: a.midRotation + (b.midRotation - a.midRotation) * t,
      neckFlexion: a.neckFlexion + (b.neckFlexion - a.neckFlexion) * t,
      neckLateralBend:
          a.neckLateralBend + (b.neckLateralBend - a.neckLateralBend) * t,
      neckRotation: a.neckRotation + (b.neckRotation - a.neckRotation) * t,
    );
  }

  /// Returns a copy with overridden fields.
  SpinePose copyWith({
    double? lowerFlexion,
    double? lowerLateralBend,
    double? lowerRotation,
    double? midFlexion,
    double? midLateralBend,
    double? midRotation,
    double? neckFlexion,
    double? neckLateralBend,
    double? neckRotation,
  }) {
    return SpinePose(
      lowerFlexion: lowerFlexion ?? this.lowerFlexion,
      lowerLateralBend: lowerLateralBend ?? this.lowerLateralBend,
      lowerRotation: lowerRotation ?? this.lowerRotation,
      midFlexion: midFlexion ?? this.midFlexion,
      midLateralBend: midLateralBend ?? this.midLateralBend,
      midRotation: midRotation ?? this.midRotation,
      neckFlexion: neckFlexion ?? this.neckFlexion,
      neckLateralBend: neckLateralBend ?? this.neckLateralBend,
      neckRotation: neckRotation ?? this.neckRotation,
    );
  }

  Map<String, dynamic> toMap() => {
        'lowerFlexion': lowerFlexion,
        'lowerLateralBend': lowerLateralBend,
        'lowerRotation': lowerRotation,
        'midFlexion': midFlexion,
        'midLateralBend': midLateralBend,
        'midRotation': midRotation,
        'neckFlexion': neckFlexion,
        'neckLateralBend': neckLateralBend,
        'neckRotation': neckRotation,
      };

  factory SpinePose.fromMap(Map<String, dynamic> map) => SpinePose(
        lowerFlexion: (map['lowerFlexion'] as num?)?.toDouble() ?? 0.0,
        lowerLateralBend: (map['lowerLateralBend'] as num?)?.toDouble() ?? 0.0,
        lowerRotation: (map['lowerRotation'] as num?)?.toDouble() ?? 0.0,
        midFlexion: (map['midFlexion'] as num?)?.toDouble() ?? 0.0,
        midLateralBend: (map['midLateralBend'] as num?)?.toDouble() ?? 0.0,
        midRotation: (map['midRotation'] as num?)?.toDouble() ?? 0.0,
        neckFlexion: (map['neckFlexion'] as num?)?.toDouble() ?? 0.0,
        neckLateralBend: (map['neckLateralBend'] as num?)?.toDouble() ?? 0.0,
        neckRotation: (map['neckRotation'] as num?)?.toDouble() ?? 0.0,
      );

  @override
  bool operator ==(Object other) =>
      other is SpinePose &&
      other.lowerFlexion == lowerFlexion &&
      other.lowerLateralBend == lowerLateralBend &&
      other.lowerRotation == lowerRotation &&
      other.midFlexion == midFlexion &&
      other.midLateralBend == midLateralBend &&
      other.midRotation == midRotation &&
      other.neckFlexion == neckFlexion &&
      other.neckLateralBend == neckLateralBend &&
      other.neckRotation == neckRotation;

  @override
  int get hashCode => Object.hash(
        lowerFlexion,
        lowerLateralBend,
        lowerRotation,
        midFlexion,
        midLateralBend,
        midRotation,
        neckFlexion,
        neckLateralBend,
        neckRotation,
      );
}
