import 'package:flutter/painting.dart';
import '../models/human_pose.dart';
import 'skeleton_resolver.dart';

/// Paints a procedural 2D skeleton representation of a [HumanPose] onto
/// a [Canvas]. This is the default renderer used by [HumanModel].
///
/// The renderer uses forward kinematics to derive bone positions from
/// joint angles and then draws them as lines with joint dots.
class SkeletonPainter {
  /// The primary colour for the skeleton (bones/lines).
  final Color primaryColor;

  /// The colour for joint dots.
  final Color jointColor;

  /// Stroke width multiplier (default 1.0).
  final double strokeScale;

  /// Whether to draw joint dots at each articulation point.
  final bool showJoints;

  /// Whether to draw a stylised filled silhouette around the skeleton.
  final bool showSilhouette;

  /// Silhouette fill colour.
  final Color silhouetteColor;

  const SkeletonPainter({
    this.primaryColor = const Color(0xFF4FC3F7),
    this.jointColor = const Color(0xFFFFFFFF),
    this.strokeScale = 1.0,
    this.showJoints = true,
    this.showSilhouette = true,
    this.silhouetteColor = const Color(0x204FC3F7),
  });

  /// Paints the skeleton for [pose] onto [canvas] within [size].
  void paint(Canvas canvas, Size size, HumanPose pose) {
    final bones = SkeletonResolver.resolve(pose, size);

    if (showSilhouette) {
      _paintSilhouette(canvas, size, bones);
    }
    _paintBones(canvas, size, bones);
    if (showJoints) {
      _paintJoints(canvas, size, bones);
    }
  }

  // ── Bone lines ───────────────────────────────────────────────────────────

  void _paintBones(Canvas canvas, Size size, List<SkeletonBone> bones) {
    for (final bone in bones) {
      if (bone.type == BoneType.head) {
        _paintHead(canvas, size, bone);
        continue;
      }
      final paint = _bonePaint(bone.type);
      canvas.drawLine(bone.start.toOffset(), bone.end.toOffset(), paint);
    }
  }

  void _paintHead(Canvas canvas, Size size, SkeletonBone bone) {
    final radius = (size.height / 220.0) * 11;
    final paint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * strokeScale;
    canvas.drawCircle(bone.start.toOffset(), radius, paint);
    // Filled inner circle
    canvas.drawCircle(
      bone.start.toOffset(),
      radius * 0.6,
      Paint()..color = primaryColor.withValues(alpha: 0.25),
    );
  }

  Paint _bonePaint(BoneType type) {
    final baseWidth = switch (type) {
      BoneType.spine => 4.0,
      BoneType.shoulder || BoneType.hip => 4.0,
      BoneType.thigh => 5.0,
      BoneType.shin => 4.0,
      BoneType.upperArm => 4.0,
      BoneType.forearm => 3.5,
      BoneType.hand || BoneType.foot => 2.5,
      BoneType.palm => 1.8,
      BoneType.fingerProximal => 1.8,
      BoneType.fingerIntermediate => 1.4,
      BoneType.fingerDistal => 1.1,
      _ => 3.0,
    };

    return Paint()
      ..color = primaryColor
      ..strokeWidth = baseWidth * strokeScale
      ..strokeCap = StrokeCap.round;
  }

  // ── Joint dots ───────────────────────────────────────────────────────────

  void _paintJoints(Canvas canvas, Size size, List<SkeletonBone> bones) {
    final scale = size.height / 220.0;
    final paint = Paint()
      ..color = jointColor
      ..style = PaintingStyle.fill;
    final outline = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * strokeScale;

    final drawn = <Offset>{};
    for (final bone in bones) {
      if (bone.type == BoneType.head) continue;
      for (final pt in [bone.start.toOffset(), bone.end.toOffset()]) {
        if (drawn.contains(pt)) continue;
        drawn.add(pt);
        final r = _jointRadius(bone.type, scale);
        canvas.drawCircle(pt, r, paint);
        canvas.drawCircle(pt, r, outline);
      }
    }
  }

  double _jointRadius(BoneType type, double scale) {
    return switch (type) {
      BoneType.spine || BoneType.shoulder || BoneType.hip => 4.0 * scale,
      BoneType.thigh || BoneType.shin => 5.0 * scale,
      BoneType.upperArm || BoneType.forearm => 4.0 * scale,
      BoneType.hand || BoneType.foot => 3.0 * scale,
      BoneType.palm || BoneType.fingerProximal => 1.8 * scale,
      BoneType.fingerIntermediate || BoneType.fingerDistal => 1.3 * scale,
      _ => 3.0 * scale,
    };
  }

  // ── Silhouette ───────────────────────────────────────────────────────────

  void _paintSilhouette(Canvas canvas, Size size, List<SkeletonBone> bones) {
    // Build a capsule path along each primary limb bone to form a continuous body volume.
    final scale = size.height / 220.0;
    final r = 11.0 * scale;
    final paint = Paint()
      ..color = silhouetteColor
      ..style = PaintingStyle.fill;

    for (final b in bones) {
      if (b.type == BoneType.head ||
          b.type == BoneType.palm ||
          b.type == BoneType.fingerProximal ||
          b.type == BoneType.fingerIntermediate ||
          b.type == BoneType.fingerDistal) {
        continue;
      }
      final s = _silhouetteScale(b.type);
      final radius = r * s;
      final start = b.start.toOffset();
      final end = b.end.toOffset();

      // Draw rounded capsule connecting start and end
      final d = end - start;
      if (d.distance > 0.1) {
        final normal = Offset(-d.dy, d.dx) / d.distance * radius;
        final path = Path()
          ..moveTo(start.dx + normal.dx, start.dy + normal.dy)
          ..lineTo(end.dx + normal.dx, end.dy + normal.dy)
          ..arcToPoint(
            Offset(end.dx - normal.dx, end.dy - normal.dy),
            radius: Radius.circular(radius),
          )
          ..lineTo(start.dx - normal.dx, start.dy - normal.dy)
          ..arcToPoint(
            Offset(start.dx + normal.dx, start.dy + normal.dy),
            radius: Radius.circular(radius),
          )
          ..close();
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(start, radius, paint);
      }
    }
  }

  double _silhouetteScale(BoneType type) {
    return switch (type) {
      BoneType.spine => 1.8,
      BoneType.thigh => 1.6,
      BoneType.shin => 1.3,
      BoneType.upperArm => 1.2,
      BoneType.forearm => 1.0,
      _ => 0.8,
    };
  }
}
