import 'finger_pose.dart';

/// Describes the pose of a hand (wrist + 5 fingers).
///
/// All angles are in **degrees**. Zero is the anatomical neutral position.
class HandPose {
  /// Wrist flexion/extension in degrees. Positive = flexion (palm toward forearm).
  /// Range: –70° (extension) to 80° (flexion).
  final double wristFlexion;

  /// Wrist radial/ulnar deviation in degrees. Positive = ulnar (toward pinky).
  /// Range: –20° (radial) to 30° (ulnar).
  final double wristDeviation;

  /// Thumb pose.
  final FingerPose thumb;

  /// Index finger pose.
  final FingerPose index;

  /// Middle finger pose.
  final FingerPose middle;

  /// Ring finger pose.
  final FingerPose ring;

  /// Pinky/little finger pose.
  final FingerPose pinky;

  const HandPose({
    this.wristFlexion = 0,
    this.wristDeviation = 0,
    this.thumb = const FingerPose(),
    this.index = const FingerPose(),
    this.middle = const FingerPose(),
    this.ring = const FingerPose(),
    this.pinky = const FingerPose(),
  });

  /// Convenience: all fingers curled by [curl] (0–100).
  factory HandPose.fist(double curl) {
    final f = FingerPose.fromCurl(curl);
    return HandPose(
      thumb: FingerPose.fromCurl(curl * 0.8),
      index: f,
      middle: f,
      ring: f,
      pinky: f,
    );
  }

  /// Linearly interpolates between two [HandPose]s.
  static HandPose lerp(HandPose a, HandPose b, double t) {
    return HandPose(
      wristFlexion: a.wristFlexion + (b.wristFlexion - a.wristFlexion) * t,
      wristDeviation:
          a.wristDeviation + (b.wristDeviation - a.wristDeviation) * t,
      thumb: FingerPose.lerp(a.thumb, b.thumb, t),
      index: FingerPose.lerp(a.index, b.index, t),
      middle: FingerPose.lerp(a.middle, b.middle, t),
      ring: FingerPose.lerp(a.ring, b.ring, t),
      pinky: FingerPose.lerp(a.pinky, b.pinky, t),
    );
  }

  /// Returns a copy with overridden fields.
  HandPose copyWith({
    double? wristFlexion,
    double? wristDeviation,
    FingerPose? thumb,
    FingerPose? index,
    FingerPose? middle,
    FingerPose? ring,
    FingerPose? pinky,
  }) {
    return HandPose(
      wristFlexion: wristFlexion ?? this.wristFlexion,
      wristDeviation: wristDeviation ?? this.wristDeviation,
      thumb: thumb ?? this.thumb,
      index: index ?? this.index,
      middle: middle ?? this.middle,
      ring: ring ?? this.ring,
      pinky: pinky ?? this.pinky,
    );
  }

  Map<String, dynamic> toMap() => {
        'wristFlexion': wristFlexion,
        'wristDeviation': wristDeviation,
        'thumb': thumb.toMap(),
        'index': index.toMap(),
        'middle': middle.toMap(),
        'ring': ring.toMap(),
        'pinky': pinky.toMap(),
      };

  factory HandPose.fromMap(Map<String, dynamic> map) => HandPose(
        wristFlexion: (map['wristFlexion'] as num?)?.toDouble() ?? 0.0,
        wristDeviation: (map['wristDeviation'] as num?)?.toDouble() ?? 0.0,
        thumb: map['thumb'] is Map<String, dynamic>
            ? FingerPose.fromMap(map['thumb'] as Map<String, dynamic>)
            : const FingerPose(),
        index: map['index'] is Map<String, dynamic>
            ? FingerPose.fromMap(map['index'] as Map<String, dynamic>)
            : const FingerPose(),
        middle: map['middle'] is Map<String, dynamic>
            ? FingerPose.fromMap(map['middle'] as Map<String, dynamic>)
            : const FingerPose(),
        ring: map['ring'] is Map<String, dynamic>
            ? FingerPose.fromMap(map['ring'] as Map<String, dynamic>)
            : const FingerPose(),
        pinky: map['pinky'] is Map<String, dynamic>
            ? FingerPose.fromMap(map['pinky'] as Map<String, dynamic>)
            : const FingerPose(),
      );

  @override
  bool operator ==(Object other) =>
      other is HandPose &&
      other.wristFlexion == wristFlexion &&
      other.wristDeviation == wristDeviation &&
      other.thumb == thumb &&
      other.index == index &&
      other.middle == middle &&
      other.ring == ring &&
      other.pinky == pinky;

  @override
  int get hashCode => Object.hash(
        wristFlexion,
        wristDeviation,
        thumb,
        index,
        middle,
        ring,
        pinky,
      );
}
