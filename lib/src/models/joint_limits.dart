/// Defines the permitted angular range for a joint.
///
/// All angles are in **degrees**. Values outside this range will be clamped
/// (in clamping mode) or throw an assertion (in strict mode).
class JointLimit {
  /// Minimum allowed angle (degrees).
  final double min;

  /// Maximum allowed angle (degrees).
  final double max;

  const JointLimit({required this.min, required this.max});

  /// Clamps [angle] to the [min]..[max] range.
  double clamp(double angle) => angle.clamp(min, max);

  /// Returns true if [angle] is within the permitted range.
  bool isValid(double angle) => angle >= min && angle <= max;

  @override
  String toString() => 'JointLimit($min° … $max°)';
}

/// A curated set of approximate anatomical joint limits.
///
/// These are design guidelines, **not** medical-grade values. Real ranges
/// vary by person, age, and movement context.
class JointLimits {
  // ── Shoulder ────────────────────────────────────────────────────────────
  static const JointLimit shoulderFlexion = JointLimit(min: -60, max: 180);
  static const JointLimit shoulderAbduction = JointLimit(min: 0, max: 180);
  static const JointLimit shoulderRotation = JointLimit(min: -90, max: 70);

  // ── Elbow ───────────────────────────────────────────────────────────────
  static const JointLimit elbowFlexion = JointLimit(min: 0, max: 145);

  // ── Forearm ─────────────────────────────────────────────────────────────
  static const JointLimit forearmRotation = JointLimit(min: -90, max: 90);

  // ── Wrist ───────────────────────────────────────────────────────────────
  static const JointLimit wristFlexion = JointLimit(min: -70, max: 80);
  static const JointLimit wristDeviation = JointLimit(min: -20, max: 30);

  // ── Finger joints ───────────────────────────────────────────────────────
  static const JointLimit fingerMcp = JointLimit(min: 0, max: 90);
  static const JointLimit fingerPip = JointLimit(min: 0, max: 100);
  static const JointLimit fingerDip = JointLimit(min: 0, max: 80);

  // ── Hip ─────────────────────────────────────────────────────────────────
  static const JointLimit hipFlexion = JointLimit(min: -30, max: 120);
  static const JointLimit hipAbduction = JointLimit(min: -30, max: 45);
  static const JointLimit hipRotation = JointLimit(min: -45, max: 45);

  // ── Knee ────────────────────────────────────────────────────────────────
  static const JointLimit kneeFlexion = JointLimit(min: 0, max: 135);

  // ── Ankle ───────────────────────────────────────────────────────────────
  static const JointLimit ankleFlexion = JointLimit(min: -50, max: 20);
  static const JointLimit footRotation = JointLimit(min: -35, max: 35);

  // ── Spine (lumbar) ──────────────────────────────────────────────────────
  static const JointLimit spineFlexion = JointLimit(min: -30, max: 40);
  static const JointLimit spineLateralBend = JointLimit(min: -25, max: 25);
  static const JointLimit spineRotation = JointLimit(min: -25, max: 25);

  // ── Neck ────────────────────────────────────────────────────────────────
  static const JointLimit neckFlexion = JointLimit(min: -60, max: 45);
  static const JointLimit neckLateralBend = JointLimit(min: -45, max: 45);
  static const JointLimit neckRotation = JointLimit(min: -70, max: 70);

  const JointLimits._();
}
