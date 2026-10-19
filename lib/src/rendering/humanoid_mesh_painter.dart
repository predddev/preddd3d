import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/human_pose.dart';
import 'skeleton_resolver.dart';

/// Style of clothing/dress worn by the 3D humanoid character.
enum DressStyle {
  /// Classic elegant A-line dress with defined waist and flared skirt.
  aLineDress,

  /// Athletic tennis/fitness dress with sporty racerback-style bodice.
  sportyDress,

  /// Flowing evening dress that drapes past the knees.
  eveningGown,

  /// Modern casual tunic dress with contemporary cut.
  tunicDress,
}

/// Rendering mode for the humanoid model widget.
enum RenderMode {
  /// Renders the complete 3D humanoid figure wearing dress/clothing.
  dressed,

  /// Renders only the skeletal joints and bones.
  skeleton,

  /// Renders the 3D dressed humanoid with glowing skeleton overlay.
  dressedWithSkeleton,
}

/// A high-aesthetic procedural 3D humanoid renderer that draws a clothed
/// character with anatomically proportioned body parts, dynamic dress draping,
/// 3D directional lighting, and articulated hands with 3-joint fingers.
class HumanoidMeshPainter {
  /// Primary color for the dress/clothing.
  final Color dressColor;

  /// Secondary accent color for dress trim, waistband, and details.
  final Color dressAccentColor;

  /// Skin tone color.
  final Color skinColor;

  /// Hair color.
  final Color hairColor;

  /// Shoe / footwear color.
  final Color shoeColor;

  /// Style of dress to render.
  final DressStyle dressStyle;

  /// Direction of the virtual key light source in degrees (default 315° = top-left).
  final double lightAngle;

  const HumanoidMeshPainter({
    this.dressColor = const Color(0xFFE91E63), // Vibrant stylish magenta/rose dress
    this.dressAccentColor = const Color(0xFFFF80AB),
    this.skinColor = const Color(0xFFF7D2BA), // Warm peach natural skin tone
    this.hairColor = const Color(0xFF2C1E1A), // Rich brunette hair
    this.shoeColor = const Color(0xFF1E1E24), // Elegant dark shoes
    this.dressStyle = DressStyle.aLineDress,
    this.lightAngle = 315.0,
  });

  /// Paints the dressed 3D humanoid for [pose] onto [canvas] within [size].
  void paint(Canvas canvas, Size size, HumanPose pose) {
    final bones = SkeletonResolver.resolve(pose, size);
    final scale = size.height / 220.0;

    // Locate core skeletal landmarks
    SkeletonBone? headBone;
    SkeletonBone? neckBone;
    SkeletonBone? shoulderBone;
    SkeletonBone? hipBone;
    final spineBones = <SkeletonBone>[];
    final leftArmBones = <SkeletonBone>[];
    final rightArmBones = <SkeletonBone>[];
    final leftLegBones = <SkeletonBone>[];
    final rightLegBones = <SkeletonBone>[];

    for (final b in bones) {
      switch (b.type) {
        case BoneType.head:
          headBone = b;
        case BoneType.neck:
          neckBone = b;
        case BoneType.shoulder:
          shoulderBone = b;
        case BoneType.hip:
          hipBone = b;
        case BoneType.spine:
          spineBones.add(b);
        case BoneType.upperArm ||
              BoneType.forearm ||
              BoneType.hand ||
              BoneType.palm ||
              BoneType.fingerProximal ||
              BoneType.fingerIntermediate ||
              BoneType.fingerDistal:
          if (b.start.x < (hipBone?.start.x ?? size.width / 2)) {
            leftArmBones.add(b);
          } else {
            rightArmBones.add(b);
          }
        case BoneType.thigh || BoneType.shin || BoneType.foot:
          if (b.start.x < (hipBone?.start.x ?? size.width / 2)) {
            leftLegBones.add(b);
          } else {
            rightLegBones.add(b);
          }
      }
    }

    // 1. Draw Legs (back layer, underneath the dress skirt)
    _paintLeg(canvas, leftLegBones, scale, isLeft: true);
    _paintLeg(canvas, rightLegBones, scale, isLeft: false);

    // 2. Draw Torso and Dress
    if (shoulderBone != null && hipBone != null && spineBones.isNotEmpty) {
      _paintDressedTorso(
        canvas,
        shoulderBone,
        hipBone,
        spineBones,
        leftLegBones,
        rightLegBones,
        scale,
      );
    }

    // 3. Draw Neck & Head with hair and facial contour
    if (neckBone != null && headBone != null) {
      _paintNeckAndHead(canvas, neckBone, headBone, scale);
    }

    // 4. Draw Arms & Hands (front layer)
    _paintArm(canvas, leftArmBones, scale, isLeft: true);
    _paintArm(canvas, rightArmBones, scale, isLeft: false);
  }

  // ── Torso & Dress ─────────────────────────────────────────────────────────

  void _paintDressedTorso(
    Canvas canvas,
    SkeletonBone shoulder,
    SkeletonBone hip,
    List<SkeletonBone> spineBones,
    List<SkeletonBone> leftLegBones,
    List<SkeletonBone> rightLegBones,
    double scale,
  ) {
    final sLeft = shoulder.start.toOffset();
    final sRight = shoulder.end.toOffset();
    final hLeft = hip.start.toOffset();
    final hRight = hip.end.toOffset();
    final waist = spineBones.length > 1
        ? spineBones[1].start.toOffset()
        : Offset((sLeft.dx + hLeft.dx) / 2, (sLeft.dy + hLeft.dy) / 2);

    final chestWidth = (sRight.dx - sLeft.dx).abs();
    final waistLeft = Offset(waist.dx - chestWidth * 0.32, waist.dy);
    final waistRight = Offset(waist.dx + chestWidth * 0.32, waist.dy);

    // ── Upper Bodice (Chest & Back) ─────────────────────────────────────────
    final bodicePath = Path()
      ..moveTo(sLeft.dx - 2 * scale, sLeft.dy + 3 * scale)
      // Scoop neckline exposing collarbone
      ..quadraticBezierTo(
        waist.dx,
        sLeft.dy + 12 * scale,
        sRight.dx + 2 * scale,
        sRight.dy + 3 * scale,
      )
      // Right side contour to waist
      ..quadraticBezierTo(
        sRight.dx + 1 * scale,
        (sRight.dy + waistRight.dy) / 2,
        waistRight.dx,
        waistRight.dy,
      )
      // Across waist
      ..lineTo(waistLeft.dx, waistLeft.dy)
      // Left side contour to shoulder
      ..quadraticBezierTo(
        sLeft.dx - 1 * scale,
        (sLeft.dy + waistLeft.dy) / 2,
        sLeft.dx - 2 * scale,
        sLeft.dy + 3 * scale,
      )
      ..close();

    // Fabric lighting shader for bodice
    final bodiceRect = Rect.fromPoints(sLeft, Offset(sRight.dx, waist.dy));
    final bodiceGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        _lighten(dressColor, 0.25), // Key highlight
        dressColor,
        _darken(dressColor, 0.20), // Ambient shadow
      ],
      stops: const [0.0, 0.55, 1.0],
    );
    canvas.drawPath(
      bodicePath,
      Paint()
        ..shader = bodiceGradient.createShader(bodiceRect)
        ..style = PaintingStyle.fill,
    );

    // Collarbone skin peek
    final collarPath = Path()
      ..moveTo(sLeft.dx + 4 * scale, sLeft.dy + 2 * scale)
      ..quadraticBezierTo(
        waist.dx,
        sLeft.dy + 11 * scale,
        sRight.dx - 4 * scale,
        sRight.dy + 2 * scale,
      )
      ..quadraticBezierTo(
        waist.dx,
        sLeft.dy + 6 * scale,
        sLeft.dx + 4 * scale,
        sLeft.dy + 2 * scale,
      )
      ..close();
    canvas.drawPath(
      collarPath,
      Paint()
        ..color = skinColor
        ..style = PaintingStyle.fill,
    );

    // ── Dress Waistband / Belt ──────────────────────────────────────────────
    final beltHeight = 5.0 * scale;
    final beltPath = Path()
      ..moveTo(waistLeft.dx - 1 * scale, waistLeft.dy - beltHeight / 2)
      ..lineTo(waistRight.dx + 1 * scale, waistRight.dy - beltHeight / 2)
      ..lineTo(waistRight.dx + 1 * scale, waistRight.dy + beltHeight / 2)
      ..lineTo(waistLeft.dx - 1 * scale, waistLeft.dy + beltHeight / 2)
      ..close();

    canvas.drawPath(
      beltPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _lighten(dressAccentColor, 0.3),
            dressAccentColor,
            _darken(dressAccentColor, 0.2),
          ],
        ).createShader(beltPath.getBounds())
        ..style = PaintingStyle.fill,
    );

    // ── Dress Skirt / Flared Hem ────────────────────────────────────────────
    // Determine dynamic skirt hem position tracking thigh angles
    final skirtLength = switch (dressStyle) {
      DressStyle.aLineDress => 32.0 * scale,
      DressStyle.sportyDress => 24.0 * scale,
      DressStyle.eveningGown => 58.0 * scale,
      DressStyle.tunicDress => 28.0 * scale,
    };

    final flareWidth = switch (dressStyle) {
      DressStyle.aLineDress => 22.0 * scale,
      DressStyle.sportyDress => 18.0 * scale,
      DressStyle.eveningGown => 26.0 * scale,
      DressStyle.tunicDress => 12.0 * scale,
    };

    // Follow thigh orientation if available
    double leftThighAngle = 0.0;
    double rightThighAngle = 0.0;
    if (leftLegBones.isNotEmpty) {
      final b = leftLegBones.first;
      leftThighAngle = math.atan2(b.end.x - b.start.x, b.end.y - b.start.y);
    }
    if (rightLegBones.isNotEmpty) {
      final b = rightLegBones.first;
      rightThighAngle = math.atan2(b.end.x - b.start.x, b.end.y - b.start.y);
    }

    final hemLeft = Offset(
      hLeft.dx - flareWidth + math.sin(leftThighAngle) * (skirtLength * 0.4),
      hLeft.dy + skirtLength,
    );
    final hemRight = Offset(
      hRight.dx + flareWidth + math.sin(rightThighAngle) * (skirtLength * 0.4),
      hRight.dy + skirtLength,
    );
    final hemCenter = Offset(
      (hemLeft.dx + hemRight.dx) / 2,
      (hemLeft.dy + hemRight.dy) / 2 + 4.0 * scale,
    );

    // Draw shadow underneath the skirt hem
    final shadowPath = Path()
      ..moveTo(hemLeft.dx + 4 * scale, hemLeft.dy - 1 * scale)
      ..quadraticBezierTo(
        hemCenter.dx,
        hemCenter.dy + 4 * scale,
        hemRight.dx - 4 * scale,
        hemRight.dy - 1 * scale,
      )
      ..lineTo(hemRight.dx - 4 * scale, hemRight.dy + 5 * scale)
      ..quadraticBezierTo(
        hemCenter.dx,
        hemCenter.dy + 9 * scale,
        hemLeft.dx + 4 * scale,
        hemLeft.dy + 5 * scale,
      )
      ..close();
    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = const Color(0x35000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
    );

    // Skirt fabric outline
    final skirtPath = Path()
      ..moveTo(waistLeft.dx, waistLeft.dy + beltHeight / 2)
      ..lineTo(waistRight.dx, waistRight.dy + beltHeight / 2)
      // Right skirt hip curve
      ..quadraticBezierTo(
        hRight.dx + flareWidth * 0.6,
        (hRight.dy + hemRight.dy) * 0.48,
        hemRight.dx,
        hemRight.dy,
      )
      // Flared curved bottom hem
      ..quadraticBezierTo(
        hemCenter.dx,
        hemCenter.dy,
        hemLeft.dx,
        hemLeft.dy,
      )
      // Left skirt hip curve
      ..quadraticBezierTo(
        hLeft.dx - flareWidth * 0.6,
        (hLeft.dy + hemLeft.dy) * 0.48,
        waistLeft.dx,
        waistLeft.dy + beltHeight / 2,
      )
      ..close();

    final skirtBounds = skirtPath.getBounds();
    final skirtGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        _lighten(dressColor, 0.22),
        dressColor,
        _darken(dressColor, 0.25),
      ],
      stops: const [0.0, 0.50, 1.0],
    );

    canvas.drawPath(
      skirtPath,
      Paint()
        ..shader = skirtGradient.createShader(skirtBounds)
        ..style = PaintingStyle.fill,
    );

    // Delicate skirt pleat folds
    final pleatPaint = Paint()
      ..color = _lighten(dressColor, 0.15).withValues(alpha: 0.4)
      ..strokeWidth = 1.2 * scale
      ..style = PaintingStyle.stroke;

    final centerWaistX = (waistLeft.dx + waistRight.dx) / 2;
    final waistY = waist.dy + beltHeight / 2;

    for (var i = -2; i <= 2; i++) {
      final wx = centerWaistX + i * 4.5 * scale;
      final hx = hemCenter.dx + i * (flareWidth * 0.42);
      final p = Path()
        ..moveTo(wx, waistY)
        ..quadraticBezierTo(
          (wx + hx) / 2,
          (waistY + hemCenter.dy) / 2,
          hx,
          hemCenter.dy - 1 * scale,
        );
      canvas.drawPath(p, pleatPaint);
    }

    // Hemline decorative piping
    final hemTrimPaint = Paint()
      ..color = dressAccentColor
      ..strokeWidth = 1.8 * scale
      ..style = PaintingStyle.stroke;

    final hemTrimPath = Path()
      ..moveTo(hemLeft.dx, hemLeft.dy)
      ..quadraticBezierTo(hemCenter.dx, hemCenter.dy, hemRight.dx, hemRight.dy);
    canvas.drawPath(hemTrimPath, hemTrimPaint);
  }

  // ── Head, Hair & Neck ─────────────────────────────────────────────────────

  void _paintNeckAndHead(
    Canvas canvas,
    SkeletonBone neck,
    SkeletonBone head,
    double scale,
  ) {
    final headPt = head.start.toOffset();
    final neckPt = neck.start.toOffset();
    final headRadius = 11.5 * scale;

    // ── 1. Neck ─────────────────────────────────────────────────────────────
    final neckWidth = 6.0 * scale;
    final neckPath = Path()
      ..moveTo(headPt.dx - neckWidth, headPt.dy + 4 * scale)
      ..lineTo(headPt.dx + neckWidth, headPt.dy + 4 * scale)
      ..lineTo(neckPt.dx + neckWidth * 1.1, neckPt.dy)
      ..lineTo(neckPt.dx - neckWidth * 1.1, neckPt.dy)
      ..close();

    canvas.drawPath(
      neckPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            skinColor,
            _darken(skinColor, 0.15),
          ],
        ).createShader(neckPath.getBounds())
        ..style = PaintingStyle.fill,
    );

    // ── 2. Head Silhouette & Skin Shading ───────────────────────────────────
    final headBounds = Rect.fromCircle(center: headPt, radius: headRadius);
    final headShader = RadialGradient(
      center: const Alignment(-0.35, -0.40), // Key light source
      radius: 0.85,
      colors: [
        _lighten(skinColor, 0.25),
        skinColor,
        _darken(skinColor, 0.18),
      ],
      stops: const [0.0, 0.65, 1.0],
    ).createShader(headBounds);

    canvas.drawOval(
      Rect.fromCenter(
        center: headPt,
        width: headRadius * 1.85,
        height: headRadius * 2.3,
      ),
      Paint()..shader = headShader,
    );

    // ── 3. Stylized Hair ────────────────────────────────────────────────────
    final hairBounds = Rect.fromCircle(
      center: Offset(headPt.dx, headPt.dy - 3 * scale),
      radius: headRadius * 1.25,
    );

    final hairPath = Path()
      // Top scalp curvature
      ..moveTo(headPt.dx - headRadius * 0.95, headPt.dy + 2 * scale)
      ..cubicTo(
        headPt.dx - headRadius * 1.2,
        headPt.dy - headRadius * 1.5,
        headPt.dx + headRadius * 1.2,
        headPt.dy - headRadius * 1.5,
        headPt.dx + headRadius * 0.95,
        headPt.dy + 2 * scale,
      )
      // Right fringe
      ..quadraticBezierTo(
        headPt.dx + headRadius * 0.5,
        headPt.dy - headRadius * 0.3,
        headPt.dx,
        headPt.dy - headRadius * 0.5,
      )
      // Left fringe
      ..quadraticBezierTo(
        headPt.dx - headRadius * 0.5,
        headPt.dy - headRadius * 0.3,
        headPt.dx - headRadius * 0.95,
        headPt.dy + 2 * scale,
      )
      ..close();

    final hairShader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        _lighten(hairColor, 0.30),
        hairColor,
        _darken(hairColor, 0.20),
      ],
    ).createShader(hairBounds);

    canvas.drawPath(hairPath, Paint()..shader = hairShader);

    // Hair shine highlight arc
    final hairShine = Path()
      ..addArc(
        Rect.fromCircle(
          center: Offset(headPt.dx, headPt.dy - 2 * scale),
          radius: headRadius * 0.95,
        ),
        math.pi * 1.15,
        math.pi * 0.5,
      );
    canvas.drawPath(
      hairShine,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * scale,
    );
  }

  // ── Arms & Hands (With 3-joint fingers) ───────────────────────────────────

  void _paintArm(
    Canvas canvas,
    List<SkeletonBone> armBones,
    double scale, {
    required bool isLeft,
  }) {
    if (armBones.isEmpty) return;

    SkeletonBone? upperArm;
    SkeletonBone? forearm;
    final fingerBones = <SkeletonBone>[];

    for (final b in armBones) {
      if (b.type == BoneType.upperArm) upperArm = b;
      if (b.type == BoneType.forearm) forearm = b;
      if (b.type == BoneType.fingerProximal ||
          b.type == BoneType.fingerIntermediate ||
          b.type == BoneType.fingerDistal ||
          b.type == BoneType.palm ||
          b.type == BoneType.hand) {
        fingerBones.add(b);
      }
    }

    // 1. Upper arm cylinder with sleeve cap
    if (upperArm != null) {
      _paintLimbSegment(
        canvas,
        upperArm.start.toOffset(),
        upperArm.end.toOffset(),
        topRadius: 5.5 * scale,
        bottomRadius: 4.5 * scale,
        color: skinColor,
      );

      // Cute dress shoulder sleeve cap
      _paintSleeveCap(canvas, upperArm.start.toOffset(), scale, isLeft);
    }

    // 2. Forearm cylinder
    if (forearm != null) {
      _paintLimbSegment(
        canvas,
        forearm.start.toOffset(),
        forearm.end.toOffset(),
        topRadius: 4.5 * scale,
        bottomRadius: 3.2 * scale,
        color: skinColor,
      );
    }

    // 3. Hands & Articulated 3-Joint Fingers
    _paintFingersAndHand(canvas, fingerBones, scale);
  }

  void _paintSleeveCap(
    Canvas canvas,
    Offset shoulderPt,
    double scale,
    bool isLeft,
  ) {
    final r = 6.0 * scale;
    final sleeveRect = Rect.fromCircle(center: shoulderPt, radius: r);
    final sleeveGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        _lighten(dressColor, 0.25),
        dressColor,
        _darken(dressColor, 0.15),
      ],
    ).createShader(sleeveRect);

    canvas.drawCircle(shoulderPt, r, Paint()..shader = sleeveGradient);
  }

  void _paintFingersAndHand(
    Canvas canvas,
    List<SkeletonBone> bones,
    double scale,
  ) {
    final jointPaint = Paint()
      ..color = _darken(skinColor, 0.15)
      ..style = PaintingStyle.fill;

    final bonePaint = Paint()
      ..color = skinColor
      ..strokeCap = StrokeCap.round;

    final outlinePaint = Paint()
      ..color = _darken(skinColor, 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 * scale;

    for (final b in bones) {
      final start = b.start.toOffset();
      final end = b.end.toOffset();
      final strokeW = switch (b.type) {
        BoneType.hand || BoneType.palm => 4.0 * scale,
        BoneType.fingerProximal => 2.6 * scale,
        BoneType.fingerIntermediate => 2.1 * scale,
        BoneType.fingerDistal => 1.7 * scale,
        _ => 2.0 * scale,
      };

      bonePaint.strokeWidth = strokeW;
      canvas.drawLine(start, end, bonePaint);

      // Draw subtle joint articulation sphere
      final jointRadius = switch (b.type) {
        BoneType.fingerProximal => 1.5 * scale,
        BoneType.fingerIntermediate => 1.3 * scale,
        BoneType.fingerDistal => 1.1 * scale,
        _ => 1.8 * scale,
      };

      canvas.drawCircle(end, jointRadius, jointPaint);
      canvas.drawCircle(end, jointRadius, outlinePaint);
    }
  }

  // ── Legs & Shoes ──────────────────────────────────────────────────────────

  void _paintLeg(
    Canvas canvas,
    List<SkeletonBone> legBones,
    double scale, {
    required bool isLeft,
  }) {
    if (legBones.isEmpty) return;

    SkeletonBone? thigh;
    SkeletonBone? shin;
    SkeletonBone? foot;

    for (final b in legBones) {
      if (b.type == BoneType.thigh) thigh = b;
      if (b.type == BoneType.shin) shin = b;
      if (b.type == BoneType.foot) foot = b;
    }

    // 1. Thigh
    if (thigh != null) {
      _paintLimbSegment(
        canvas,
        thigh.start.toOffset(),
        thigh.end.toOffset(),
        topRadius: 7.0 * scale,
        bottomRadius: 5.2 * scale,
        color: skinColor,
      );
    }

    // 2. Knee contour
    if (thigh != null) {
      canvas.drawCircle(
        thigh.end.toOffset(),
        5.2 * scale,
        Paint()
          ..color = _darken(skinColor, 0.08)
          ..style = PaintingStyle.fill,
      );
    }

    // 3. Shin & Calf
    if (shin != null) {
      _paintLimbSegment(
        canvas,
        shin.start.toOffset(),
        shin.end.toOffset(),
        topRadius: 5.2 * scale,
        bottomRadius: 3.8 * scale,
        color: skinColor,
      );
    }

    // 4. Stylish Footwear / Shoes
    if (foot != null) {
      final fStart = foot.start.toOffset();
      final fEnd = foot.end.toOffset();
      final shoeRadius = 4.2 * scale;

      final shoePath = Path()
        ..moveTo(fStart.dx - shoeRadius * 0.7, fStart.dy)
        ..lineTo(fEnd.dx, fEnd.dy)
        ..lineTo(fEnd.dx + (isLeft ? -4 * scale : 4 * scale), fEnd.dy + 3 * scale)
        ..lineTo(fStart.dx, fStart.dy + 3 * scale)
        ..close();

      canvas.drawPath(
        shoePath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _lighten(shoeColor, 0.35),
              shoeColor,
            ],
          ).createShader(shoePath.getBounds())
          ..style = PaintingStyle.fill,
      );
    }
  }

  // ── General 3D Limb Cylinder Renderer ─────────────────────────────────────

  void _paintLimbSegment(
    Canvas canvas,
    Offset start,
    Offset end, {
    required double topRadius,
    required double bottomRadius,
    required Color color,
  }) {
    final d = end - start;
    if (d.distance < 0.1) return;

    final normal = Offset(-d.dy, d.dx) / d.distance;
    final p1 = start + normal * topRadius;
    final p2 = end + normal * bottomRadius;
    final p3 = end - normal * bottomRadius;
    final p4 = start - normal * topRadius;

    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..arcToPoint(p3, radius: Radius.circular(bottomRadius))
      ..lineTo(p4.dx, p4.dy)
      ..arcToPoint(p1, radius: Radius.circular(topRadius))
      ..close();

    final bounds = path.getBounds();
    final shader = LinearGradient(
      begin: Alignment(-normal.dx, -normal.dy),
      end: Alignment(normal.dx, normal.dy),
      colors: [
        _lighten(color, 0.22), // 3D highlight on lit side
        color,
        _darken(color, 0.20), // 3D ambient shadow on dark side
      ],
      stops: const [0.0, 0.55, 1.0],
    ).createShader(bounds);

    canvas.drawPath(path, Paint()..shader = shader);
  }

  // ── Color Utilities ───────────────────────────────────────────────────────

  Color _lighten(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    final l = (hsl.lightness + amount).clamp(0.0, 1.0);
    return hsl.withLightness(l).toColor();
  }

  Color _darken(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    final l = (hsl.lightness - amount).clamp(0.0, 1.0);
    return hsl.withLightness(l).toColor();
  }
}
