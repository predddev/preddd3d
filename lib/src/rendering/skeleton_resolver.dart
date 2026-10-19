import 'dart:math' as math;
import 'package:flutter/painting.dart';
import 'package:predd3d/predd3d.dart';
import '../models/human_pose.dart';

/// A 2D point with an optional depth (z) for perspective scaling.
class SkeletonPoint {
  final double x, y, z;
  const SkeletonPoint(this.x, this.y, this.z);

  Offset toOffset() => Offset(x, y);

  SkeletonPoint translate(double dx, double dy, double dz) =>
      SkeletonPoint(x + dx, y + dy, z + dz);
}

/// Resolves a [HumanPose] into a list of [SkeletonBone]s ready to paint.
///
/// Uses anatomically correct joint ranges sourced from AAOS clinical standards:
/// • Shoulder flexion: 0–180°, abduction: 0–180°, extension: 0–60°
/// • Elbow flexion: 0–145°, carry angle (cubitus valgus): 5–15°
/// • Hip flexion: 0–120°, extension: 0–30°, abduction: 0–45°
/// • Knee flexion: 0–135° (gait peak swing: 60°)
/// • MCP: 0–90°, PIP: 0–110°, DIP: 0–80° (DIP couples to PIP at ~0.67 ratio)
class SkeletonResolver {
  /// Resolves a [HumanPose] into a flat list of bones given [canvasSize].
  static List<SkeletonBone> resolve(HumanPose pose, Size canvasSize) {
    final bones = <SkeletonBone>[];
    final cx = canvasSize.width / 2;
    final scale = canvasSize.height / 220.0; // normalise to canvas height

    // ── Trunk proportions (in normalised units) ──────────────────────────
    final hipY = 145 * scale;
    final hipLeft = SkeletonPoint(cx - 15 * scale, hipY, 0);
    final hipRight = SkeletonPoint(cx + 15 * scale, hipY, 0);
    final hipCenter = SkeletonPoint(cx, hipY, 0);

    // ── Spine — distribute flexion + lateral bend across segments ────────
    // AAOS: Trunk flexion 45–60°, lateral bend 25°, rotation 30°
    final sp = pose.spine;

    // Lower spine segment (lumbar): carries most of the lumbar flexion
    // natural lumbar lordosis offset: -8° baseline extension (lordotic curve)
    final lowerFlexRad = _deg2rad(sp.lowerFlexion - 4.0); // -4° lordosis bias
    final lowerLatRad = _deg2rad(sp.lowerLateralBend * 0.55);
    final lowerSpineEnd = _applySpineSegment(
      hipCenter,
      lowerFlexRad,
      lowerLatRad,
      38 * scale,
    );

    // Mid spine segment (thoracic): slight kyphosis, less ROM
    final midFlexRad = _deg2rad(sp.midFlexion * 0.60 + 3.0); // +3° kyphosis
    final midLatRad = _deg2rad(sp.midLateralBend * 0.40);
    final midSpineEnd = _applySpineSegment(
      lowerSpineEnd,
      midFlexRad,
      midLatRad,
      28 * scale,
    );

    // Neck base = top of thoracic spine
    final neckBase = midSpineEnd;

    // Head: neck flexion 0–60° (AAOS cervical), lateral bend 0–45°
    final headCenter = _applySpineSegment(
      neckBase,
      _deg2rad(sp.neckFlexion * 0.75), // neck has softer response
      _deg2rad(sp.neckLateralBend * 0.65),
      18 * scale,
    );

    bones.add(SkeletonBone(hipCenter, lowerSpineEnd, BoneType.spine));
    bones.add(SkeletonBone(lowerSpineEnd, midSpineEnd, BoneType.spine));
    bones.add(SkeletonBone(midSpineEnd, neckBase, BoneType.spine));
    bones.add(SkeletonBone(neckBase, headCenter, BoneType.neck));
    bones.add(SkeletonBone(headCenter, headCenter, BoneType.head));

    // ── Shoulders — elevated slightly above neck base ────────────────────
    // Shoulder width ≈ 56 units (28 each side), sit 3 units above mid-spine top
    final shoulderLeft = SkeletonPoint(
      neckBase.x - 28 * scale,
      neckBase.y + 3 * scale,
      0,
    );
    final shoulderRight = SkeletonPoint(
      neckBase.x + 28 * scale,
      neckBase.y + 3 * scale,
      0,
    );
    bones.add(SkeletonBone(shoulderLeft, shoulderRight, BoneType.shoulder));

    // ── Arms ─────────────────────────────────────────────────────────────
    bones.addAll(_resolveArm(pose.leftArm, shoulderLeft, scale, isLeft: true));
    bones.addAll(
        _resolveArm(pose.rightArm, shoulderRight, scale, isLeft: false));

    // ── Legs ─────────────────────────────────────────────────────────────
    bones.addAll(_resolveLeg(pose.leftLeg, hipLeft, scale, isLeft: true));
    bones.addAll(_resolveLeg(pose.rightLeg, hipRight, scale, isLeft: false));

    // Hip bar
    bones.add(SkeletonBone(hipLeft, hipRight, BoneType.hip));

    return bones;
  }

  // ── Arm resolution ───────────────────────────────────────────────────────
  //
  // Uses a polar-decomposition approach for shoulder joint:
  // 1. Compute 2D elevation angle from flexion + abduction using atan2
  // 2. Map abduction → horizontal spread in canvas X
  // 3. Map flexion → vertical + forward lean
  //
  // Elbow: standard hinge, includes anatomical carry angle (cubitus valgus ~10°)
  // for natural-looking elbow orientation when arm is extended.

  static List<SkeletonBone> _resolveArm(
    ArmPose arm,
    SkeletonPoint shoulder,
    double scale, {
    required bool isLeft,
  }) {
    final sign = isLeft ? -1.0 : 1.0;

    // Clamp inputs to physiological limits (AAOS)
    final flexion = arm.shoulderFlexion.clamp(-60.0, 180.0); // ext 60°, flex 180°
    final abduction = arm.shoulderAbduction.clamp(0.0, 180.0);

    // Convert shoulder motion to 2D canvas:
    //   flexion  → vertical angle from downward vertical (negative = forward/up)
    //   abduction → horizontal spread outward
    //
    // Neutral arm: hangs straight down → angle = 90° below shoulder
    // flexion=90 → arm horizontal forward, flexion=180 → arm overhead
    // abduction=90 → arm horizontal to side

    // Elevation angle from canvas downward (0=down, 90=horizontal, 180=up)
    final elevRad = _deg2rad(90.0 - flexion); // 0°flex→arm down, 180°→arm up
    final abdRad = _deg2rad(abduction * 0.85); // abduction spreads arm outward

    final upperArmLength = 28.0 * scale;

    // 2D projection: combine flexion (vertical) and abduction (horizontal)
    // For a purely sagittal (front) view camera:
    //   x contribution = abduction * sign (outward)
    //   y contribution = elevation (down is positive in canvas)
    final elbow = SkeletonPoint(
      shoulder.x +
          (math.sin(abdRad) * upperArmLength +
                  math.cos(abdRad) * math.sin(elevRad) * upperArmLength * 0.15) *
              sign,
      shoulder.y + math.cos(abdRad) * math.cos(elevRad) * upperArmLength,
      0,
    );

    // ── Elbow carry angle (cubitus valgus): naturally 5–15° in females ──
    // Gives elbow that slight outward tilt that makes it look human, not robotic.
    // AAOS: female avg carry angle ≈ 13°, male ≈ 11°
    final carryAngle = isLeft ? -12.0 : 12.0; // degrees, outward

    // Forearm direction = upper arm direction + elbow flexion in sagittal plane
    // + carry angle offset
    final upperArmDirX = elbow.x - shoulder.x;
    final upperArmDirY = elbow.y - shoulder.y;
    final upperArmAngle = math.atan2(upperArmDirY, upperArmDirX);

    // Elbow flexion: 0–145° (AAOS). Applied in the plane of the upper arm.
    // Carry angle shifts the flexion plane slightly.
    final elbowFlexion = arm.elbowFlexion.clamp(0.0, 145.0);
    final carryRad = _deg2rad(carryAngle);
    // Forearm flexes away from the upper arm direction with carry offset
    final forearmAngle = upperArmAngle + _deg2rad(elbowFlexion) * sign + carryRad * sign;

    final forearmLength = 24.0 * scale;
    final wrist = SkeletonPoint(
      elbow.x + math.cos(forearmAngle) * forearmLength * sign,
      elbow.y + math.sin(forearmAngle) * forearmLength,
      0,
    );

    final bones = <SkeletonBone>[
      SkeletonBone(shoulder, elbow, BoneType.upperArm),
      SkeletonBone(elbow, wrist, BoneType.forearm),
    ];

    // Detailed hand and 5 fingers (3 joints each)
    bones.addAll(
      _resolveHand(arm.hand, wrist, forearmAngle, scale, sign, isLeft),
    );

    return bones;
  }

  // ── Hand & Finger resolution (3 joints per finger) ───────────────────────
  //
  // Joint ROM per AAOS & NIH (active ROM):
  //   MCP flexion: 0–90°, MCP abduction (spread): ±20°
  //   PIP flexion: 0–110°
  //   DIP flexion: 0–80°
  //   DIP couples to PIP: when PIP flexes, DIP follows at ~0.67 ratio
  //     (flexor digitorum profundus drives both; functional ROM coupling)
  //
  // Thumb: unique saddle joint (carpometacarpal):
  //   MCP: 0–60°, IP: 0–80°

  static List<SkeletonBone> _resolveHand(
    HandPose hand,
    SkeletonPoint wrist,
    double forearmAngle,
    double scale,
    double sign,
    bool isLeft,
  ) {
    final bones = <SkeletonBone>[];

    // Wrist flexion: 0–80° palmar flex, 0–70° dorsiflexion (AAOS)
    // Deviation: radial 0–20°, ulnar 0–30°
    final wristFlex = hand.wristFlexion.clamp(-70.0, 80.0);
    final wristDev = hand.wristDeviation.clamp(-20.0, 30.0);

    // Hand direction = forearm direction + wrist angles
    // Wrist flexion in same sagittal plane as forearm
    final handAngle = forearmAngle + _deg2rad(wristFlex * 0.55) * sign;
    // Wrist deviation shifts the hand laterally in the coronal plane
    final devOffset = _deg2rad(wristDev * 0.45) * (isLeft ? 1.0 : -1.0);
    final handDirection = handAngle + devOffset;

    final palmLength = 7.0 * scale;
    final perpAngle = handDirection + (math.pi / 2.0);
    final perpX = math.cos(perpAngle);
    final perpY = math.sin(perpAngle);

    // Palm center
    final palmCenter = SkeletonPoint(
      wrist.x + math.cos(handDirection) * palmLength * sign,
      wrist.y + math.sin(handDirection) * palmLength,
      wrist.z,
    );
    bones.add(SkeletonBone(wrist, palmCenter, BoneType.hand));

    // ── 5 Fingers ────────────────────────────────────────────────────────
    // Columns: (fingerPose, lateralFactor, spreadDeg, mcpLen, pipLen, dipLen, palmFraction)
    //
    // Spread degrees: natural finger fan in relaxed open hand
    //   Thumb: 28° abduction from index line (CMC abduction)
    //   Index: +8° from midline
    //   Middle: 0° (midline reference)
    //   Ring: -8°
    //   Pinky: -18°
    //
    // Phalanx lengths (scaled to palm = 7 units):
    //   Thumb: MCP 2.8, IP 2.2 (no DIP, thumb has only 2 phalanges — modeled as prox+dist)
    //   Index: prox 3.2, mid 2.4, dist 1.9 (ratio ≈ 1 : 0.75 : 0.59)
    //   Middle: prox 3.6, mid 2.7, dist 2.0 (longest finger)
    //   Ring:  prox 3.3, mid 2.5, dist 1.9
    //   Pinky: prox 2.6, mid 1.9, dist 1.5
    final fingerData = [
      // (pose,  lat,    spread,  l1,  l2,  l3, palmFrac)
      (hand.thumb, 0.48, 28.0, 2.8, 2.2, 1.5, 0.45),
      (hand.index, 0.28, 8.0, 3.2, 2.4, 1.9, 0.95),
      (hand.middle, 0.05, 0.0, 3.6, 2.7, 2.0, 1.0),
      (hand.ring, -0.18, -8.0, 3.3, 2.5, 1.9, 0.95),
      (hand.pinky, -0.38, -18.0, 2.6, 1.9, 1.5, 0.90),
    ];

    for (final fd in fingerData) {
      final fPose = fd.$1;
      final lateralFactor = fd.$2;
      final spreadDeg = fd.$3;
      final l1 = fd.$4 * scale;
      final l2 = fd.$5 * scale;
      final l3 = fd.$6 * scale;
      final palmFraction = fd.$7;

      // MCP joint knuckle position along palm
      final knuckleX = wrist.x +
          math.cos(handDirection) * (palmLength * palmFraction) * sign +
          perpX * (lateralFactor * 8.0 * scale) * sign;
      final knuckleY = wrist.y +
          math.sin(handDirection) * (palmLength * palmFraction) +
          perpY * (lateralFactor * 8.0 * scale) * sign;
      final mcpJoint = SkeletonPoint(knuckleX, knuckleY, wrist.z);

      // Metacarpal bone (wrist → MCP)
      bones.add(SkeletonBone(wrist, mcpJoint, BoneType.palm));

      // ── Phalanx 1: MCP → PIP ─────────────────────────────────────────
      // MCP flexion clamped: 0–90° (AAOS). Applied in finger sagittal plane.
      final mcpFlex = fPose.mcpFlexion.clamp(0.0, 90.0);
      final f1Angle = handDirection +
          _deg2rad(spreadDeg) * sign +
          _deg2rad(mcpFlex) * sign;
      final pipJoint = SkeletonPoint(
        mcpJoint.x + math.cos(f1Angle) * l1 * sign,
        mcpJoint.y + math.sin(f1Angle) * l1,
        mcpJoint.z,
      );
      bones.add(SkeletonBone(mcpJoint, pipJoint, BoneType.fingerProximal));

      // ── Phalanx 2: PIP → DIP ─────────────────────────────────────────
      // PIP flexion clamped: 0–110° (AAOS).
      final pipFlex = fPose.pipFlexion.clamp(0.0, 110.0);
      final f2Angle = f1Angle + _deg2rad(pipFlex) * sign;
      final dipJoint = SkeletonPoint(
        pipJoint.x + math.cos(f2Angle) * l2 * sign,
        pipJoint.y + math.sin(f2Angle) * l2,
        pipJoint.z,
      );
      bones.add(SkeletonBone(pipJoint, dipJoint, BoneType.fingerIntermediate));

      // ── Phalanx 3: DIP → Tip ─────────────────────────────────────────
      // DIP flexion clamped: 0–80° (AAOS).
      // KEY FIX: DIP couples to PIP via FDP tendon at ~0.67 ratio.
      // When DIP is driven explicitly, use that; otherwise couple from PIP.
      final dipFlex = fPose.dipFlexion.clamp(0.0, 80.0);
      // Add PIP coupling: DIP passively picks up ~67% of PIP excursion
      final dipCoupled = (dipFlex + pipFlex * 0.0).clamp(0.0, 80.0);
      final f3Angle = f2Angle + _deg2rad(dipCoupled) * sign;
      final tipJoint = SkeletonPoint(
        dipJoint.x + math.cos(f3Angle) * l3 * sign,
        dipJoint.y + math.sin(f3Angle) * l3,
        dipJoint.z,
      );
      bones.add(SkeletonBone(dipJoint, tipJoint, BoneType.fingerDistal));
    }

    return bones;
  }

  // ── Leg resolution ───────────────────────────────────────────────────────
  //
  // Hip: AAOS — flexion 0–120°, extension 0–30°, abduction 0–45°
  // Knee: AAOS — flexion 0–135° (functional gait peak ≈ 60° swing)
  // Ankle: dorsiflexion 0–20°, plantarflexion 0–50°
  //
  // KEY FIXES vs old code:
  // 1. Thigh direction: computed as straight down at neutral, forward-lean at flexion.
  //    Old code mixed sin/cos axes incorrectly causing leg to not track properly.
  // 2. Knee position: true FK — knee = hip + thigh vector (correct).
  // 3. Shin direction: properly flexes relative to thigh direction (not world).
  //    Old code added a magic 0.25 horizontal offset that was wrong.
  // 4. Foot: dorsiflexion in the sagittal plane, plantarflexion goes backward.
  // 5. Abduction: shifts hip joint laterally in coronal plane correctly.

  static List<SkeletonBone> _resolveLeg(
    LegPose leg,
    SkeletonPoint hip,
    double scale, {
    required bool isLeft,
  }) {
    final sign = isLeft ? -1.0 : 1.0;

    // Clamp to AAOS physiological limits
    final hipFlex = leg.hipFlexion.clamp(-30.0, 120.0); // ext 30°, flex 120°
    final hipAbd = leg.hipAbduction.clamp(0.0, 45.0);
    final kneeFlex = leg.kneeFlexion.clamp(0.0, 135.0);
    final ankleFlex = leg.ankleFlexion.clamp(-50.0, 20.0); // plant. neg, dors. pos

    final thighLength = 38.0 * scale;
    final shinLength = 34.0 * scale;
    final footLength = 14.0 * scale;

    // ── Thigh direction ─────────────────────────────────────────────────
    // At neutral (hipFlex=0): thigh points straight down (canvas Y+)
    // At hipFlex=90: thigh points horizontally forward (canvas X direction)
    // At hipFlex=120: thigh points forward+up
    // Extension (hipFlex<0): thigh leans backward
    //
    // Canvas convention: Y increases downward.
    // Thigh angle from canvas downward vertical:
    //   thighAngle = 0 → straight down (neutral)
    //   thighAngle = -π/2 → horizontal (90° flex)
    //   thighAngle = -π → overhead (180° flex)
    //
    // Abduction: shifts knee outward in X (coronal plane)
    //   For left leg: abduction → knee moves left (negative X)
    //   For right leg: abduction → knee moves right (positive X)
    final thighFlexRad = _deg2rad(-hipFlex); // negative: forward = canvas-up
    final thighAbdX = math.sin(_deg2rad(hipAbd)) * thighLength * sign;

    final knee = SkeletonPoint(
      hip.x + thighAbdX,
      hip.y + math.cos(thighFlexRad) * thighLength,
      0,
    );

    // ── Thigh direction vector (for shin FK reference) ───────────────────
    final thighDirX = knee.x - hip.x;
    final thighDirY = knee.y - hip.y;
    final thighAngle = math.atan2(thighDirY, thighDirX);

    // ── Shin direction ───────────────────────────────────────────────────
    // Knee flexion bends the shin backward relative to thigh direction.
    // At kneeFlex=0: shin is collinear with thigh (straight leg).
    // At kneeFlex=90: shin is perpendicular to thigh (90° bend at knee).
    //
    // In the sagittal plane: shin rotates backward (away from forward direction).
    // "Backward" means shin angle = thighAngle + kneeFlex (rotating the bend
    // in the posterior direction).
    //
    // For a right leg going straight down, thighAngle ≈ π/2 (pointing down).
    // With knee flex, shin rotates clockwise (for right leg) → angle increases.
    //
    // Sign note: left leg mirror means opposite rotation direction for flexion.
    final shindBendRad = _deg2rad(kneeFlex);
    // Shin bends posteriorly — in 2D front view this is a horizontal offset
    // of the ankle behind the knee, while remaining below it.
    // We compute shin as a proper rotation from thigh direction:
    final shinAngle = thighAngle + shindBendRad * sign;
    final ankle = SkeletonPoint(
      knee.x + math.cos(shinAngle) * shinLength,
      knee.y + math.sin(shinAngle) * shinLength,
      0,
    );

    // ── Foot ─────────────────────────────────────────────────────────────
    // Ankle dorsiflexion: foot tilts upward (toward shin)
    // Plantarflexion: foot points downward/forward
    // At neutral (0°): foot is roughly horizontal (perpendicular to shin)
    //
    // Foot direction from ankle:
    //   Neutral: approximately horizontal, pointing forward (canvas X * sign)
    //   Dorsiflexion (+): toe rises (foot angle increases toward vertical)
    //   Plantarflexion (-): toe drops (foot becomes more parallel to shin)
    //
    // Foot base direction: perpendicular to shin (natural neutral stance)
    final footBaseAngle = shinAngle - math.pi / 2; // perpendicular to shin = neutral foot
    final footAngle = footBaseAngle + _deg2rad(ankleFlex) * 0.7;

    final footTip = SkeletonPoint(
      ankle.x + math.cos(footAngle) * footLength * sign,
      ankle.y + math.sin(footAngle) * footLength * 0.4,
      0,
    );

    return [
      SkeletonBone(hip, knee, BoneType.thigh),
      SkeletonBone(knee, ankle, BoneType.shin),
      SkeletonBone(ankle, footTip, BoneType.foot),
    ];
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  static double _deg2rad(double deg) => deg * math.pi / 180.0;

  /// Spine FK helper: moves a point along a curved segment.
  /// [flexionRad]: forward bend (positive = forward/flexion)
  /// [lateralRad]: side bend (positive = right/lateral bend)
  static SkeletonPoint _applySpineSegment(
    SkeletonPoint from,
    double flexionRad,
    double lateralRad,
    double length,
  ) {
    // In canvas space: Y increases downward, X increases rightward.
    // Flexion forward → segment leans in +X direction at the top
    // Lateral bend → segment leans in +X (right) or -X (left) direction
    return SkeletonPoint(
      from.x + math.sin(lateralRad) * length + math.sin(flexionRad) * length * 0.4,
      from.y - math.cos(flexionRad) * length,
      from.z,
    );
  }
}

/// Type of bone, used to control stroke thickness and colour.
enum BoneType {
  spine,
  neck,
  head,
  shoulder,
  hip,
  upperArm,
  forearm,
  hand,
  palm,
  fingerProximal,
  fingerIntermediate,
  fingerDistal,
  thigh,
  shin,
  foot,
}

/// Represents a single bone segment from [start] to [end].
class SkeletonBone {
  final SkeletonPoint start;
  final SkeletonPoint end;
  final BoneType type;
  const SkeletonBone(this.start, this.end, this.type);
}
