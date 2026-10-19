/// Describes the flexion/extension and curl of a single finger.
///
/// Uses the MCP (metacarpophalangeal), PIP (proximal interphalangeal), and
/// DIP (distal interphalangeal) joints for full control, or a convenience
/// [fingerCurl] value that drives all three joints proportionally.
///
/// All angles are in **degrees**. Zero means fully straight.
class FingerPose {
  /// MCP joint flexion (0–90°). Drives the knuckle.
  final double mcpFlexion;

  /// PIP joint flexion (0–100°). Drives the middle segment.
  final double pipFlexion;

  /// DIP joint flexion (0–80°). Drives the fingertip.
  final double dipFlexion;

  const FingerPose({
    this.mcpFlexion = 0,
    this.pipFlexion = 0,
    this.dipFlexion = 0,
  });

  /// Convenience constructor: a single [curl] value (0–100) drives all joints
  /// proportionally (MCP 0–90°, PIP 0–100°, DIP 0–80°).
  factory FingerPose.fromCurl(double curl) {
    final t = curl.clamp(0.0, 100.0) / 100.0;
    return FingerPose(
      mcpFlexion: t * 90,
      pipFlexion: t * 100,
      dipFlexion: t * 80,
    );
  }

  /// Linearly interpolates between two [FingerPose]s.
  static FingerPose lerp(FingerPose a, FingerPose b, double t) {
    return FingerPose(
      mcpFlexion: a.mcpFlexion + (b.mcpFlexion - a.mcpFlexion) * t,
      pipFlexion: a.pipFlexion + (b.pipFlexion - a.pipFlexion) * t,
      dipFlexion: a.dipFlexion + (b.dipFlexion - a.dipFlexion) * t,
    );
  }

  /// Returns a copy with overridden fields.
  FingerPose copyWith({
    double? mcpFlexion,
    double? pipFlexion,
    double? dipFlexion,
  }) {
    return FingerPose(
      mcpFlexion: mcpFlexion ?? this.mcpFlexion,
      pipFlexion: pipFlexion ?? this.pipFlexion,
      dipFlexion: dipFlexion ?? this.dipFlexion,
    );
  }

  Map<String, dynamic> toMap() => {
        'mcpFlexion': mcpFlexion,
        'pipFlexion': pipFlexion,
        'dipFlexion': dipFlexion,
      };

  factory FingerPose.fromMap(Map<String, dynamic> map) => FingerPose(
        mcpFlexion: (map['mcpFlexion'] as num?)?.toDouble() ?? 0.0,
        pipFlexion: (map['pipFlexion'] as num?)?.toDouble() ?? 0.0,
        dipFlexion: (map['dipFlexion'] as num?)?.toDouble() ?? 0.0,
      );

  @override
  bool operator ==(Object other) =>
      other is FingerPose &&
      other.mcpFlexion == mcpFlexion &&
      other.pipFlexion == pipFlexion &&
      other.dipFlexion == dipFlexion;

  @override
  int get hashCode => Object.hash(mcpFlexion, pipFlexion, dipFlexion);

  @override
  String toString() =>
      'FingerPose(mcp: $mcpFlexion°, pip: $pipFlexion°, dip: $dipFlexion°)';
}
