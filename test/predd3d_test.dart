import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:predd3d/predd3d.dart';
import 'package:predd3d/src/rendering/skeleton_resolver.dart';

void main() {
  group('JointLimits', () {
    test('JointLimit clamps values correctly', () {
      expect(JointLimits.shoulderFlexion.clamp(200), JointLimits.shoulderFlexion.max);
      expect(JointLimits.shoulderFlexion.clamp(-100), JointLimits.shoulderFlexion.min);
      expect(JointLimits.elbowFlexion.clamp(-10), JointLimits.elbowFlexion.min);
      expect(JointLimits.elbowFlexion.isValid(90), true);
      expect(JointLimits.elbowFlexion.isValid(160), false);
    });

    test('FingerPose fromCurl sets all joints proportionally', () {
      final finger = FingerPose.fromCurl(50);
      expect(finger.mcpFlexion, 45.0);
      expect(finger.pipFlexion, 50.0);
      expect(finger.dipFlexion, 40.0);
    });
  });

  group('HumanPose lerp & copyWith', () {
    test('HumanPose.lerp correctly interpolates arm angles', () {
      const poseA = HumanPose(
        rightArm: ArmPose(elbowFlexion: 0),
      );
      const poseB = HumanPose(
        rightArm: ArmPose(elbowFlexion: 100),
      );

      final mid = HumanPose.lerp(poseA, poseB, 0.5);
      expect(mid.rightArm.elbowFlexion, 50.0);
    });

    test('HumanPose.copyWith creates new instance with updated properties', () {
      const original = HumanPose.neutral;
      final updated = original.copyWith(
        leftArm: const ArmPose(shoulderAbduction: 45),
      );

      expect(updated.leftArm.shoulderAbduction, 45.0);
      expect(updated.rightArm, original.rightArm);
      expect(updated == original, false);
    });
  });

  group('HumanAnimation & Keyframes', () {
    test('evaluates keyframes correctly at specific times', () {
      final anim = HumanAnimation(
        name: 'test_anim',
        duration: const Duration(seconds: 1),
        keyframes: const [
          AnimationKeyframe(
            time: 0.0,
            pose: HumanPose(rightArm: ArmPose(elbowFlexion: 0)),
            curve: Curves.linear,
          ),
          AnimationKeyframe(
            time: 1.0,
            pose: HumanPose(rightArm: ArmPose(elbowFlexion: 100)),
            curve: Curves.linear,
          ),
        ],
      );

      final atQuarter = anim.evaluate(0.25);
      expect(atQuarter.rightArm.elbowFlexion, 25.0);

      final atHalf = anim.evaluate(0.5);
      expect(atHalf.rightArm.elbowFlexion, 50.0);

      final atEnd = anim.evaluate(1.0);
      expect(atEnd.rightArm.elbowFlexion, 100.0);
    });
  });

  group('SkeletonResolver', () {
    test('resolves bones for neutral pose', () {
      final bones = SkeletonResolver.resolve(
        HumanPose.neutral,
        const Size(300, 600),
      );

      expect(bones.isNotEmpty, true);
      expect(bones.any((b) => b.type == BoneType.spine), true);
      expect(bones.any((b) => b.type == BoneType.head), true);
      expect(bones.any((b) => b.type == BoneType.thigh), true);

      // Verify each finger has 3 joints (proximal, intermediate, distal)
      expect(bones.any((b) => b.type == BoneType.fingerProximal), true);
      expect(bones.any((b) => b.type == BoneType.fingerIntermediate), true);
      expect(bones.any((b) => b.type == BoneType.fingerDistal), true);
    });
  });

  group('HumanController & HumanModel', () {
    test('jumpTo updates pose immediately without animation', () {
      final controller = HumanController();
      const target = HumanPose(rightArm: ArmPose(elbowFlexion: 90));

      controller.jumpTo(target);

      expect(controller.pose, target);
      expect(controller.isAnimating, false);
      expect(controller.progress, 1.0);
      controller.dispose();
    });

    testWidgets('HumanModel renders in dressed and skeleton modes', (tester) async {
      final controller = HumanController();

      // Test dressed mode
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 500,
              child: HumanModel(
                controller: controller,
                renderMode: RenderMode.dressed,
                dressStyle: DressStyle.aLineDress,
              ),
            ),
          ),
        ),
      );
      expect(find.byType(HumanModel), findsOneWidget);

      // Test dressedWithSkeleton mode
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 500,
              child: HumanModel(
                controller: controller,
                renderMode: RenderMode.dressedWithSkeleton,
              ),
            ),
          ),
        ),
      );
      expect(find.byType(HumanModel), findsOneWidget);

      // Test pure skeleton mode
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 500,
              child: HumanModel(
                controller: controller,
                renderMode: RenderMode.skeleton,
              ),
            ),
          ),
        ),
      );
      expect(find.byType(HumanModel), findsOneWidget);

      controller.dispose();
    });
  });

  group('JSON Motion & Pose Serialization', () {
    test('HumanAnimation round-trips through JSON with curves', () {
      final original = HumanAnimation(
        name: 'Squat',
        duration: const Duration(milliseconds: 1500),
        looping: true,
        keyframes: const [
          AnimationKeyframe(
            time: 0.0,
            curve: Curves.linear,
            pose: HumanPose(rightLeg: LegPose(kneeFlexion: 0)),
          ),
          AnimationKeyframe(
            time: 0.5,
            curve: Curves.easeInOutCubic,
            pose: HumanPose(rightLeg: LegPose(hipFlexion: 80, kneeFlexion: 95)),
          ),
          AnimationKeyframe(
            time: 1.0,
            curve: Curves.easeOut,
            pose: HumanPose(rightLeg: LegPose(kneeFlexion: 0)),
          ),
        ],
      );

      final jsonStr = original.toJsonString();
      final decoded = HumanAnimation.fromJsonString(jsonStr);

      expect(decoded.name, 'Squat');
      expect(decoded.duration.inMilliseconds, 1500);
      expect(decoded.looping, true);
      expect(decoded.keyframes.length, 3);
      expect(decoded.keyframes[1].curve, Curves.easeInOutCubic);
      expect(decoded.evaluate(0.5).rightLeg.kneeFlexion, 95.0);
    });

    test('HumanController.jumpToJson & playJson apply pose and animation JSON', () {
      final controller = HumanController();

      controller.jumpToJson('''
        {
          "rightArm": { "shoulderFlexion": 75, "elbowFlexion": 90 }
        }
      ''');

      expect(controller.pose.rightArm.shoulderFlexion, 75.0);
      expect(controller.pose.rightArm.elbowFlexion, 90.0);

      controller.playJson('''
        {
          "name": "Curl",
          "durationMs": 0,
          "looping": false,
          "keyframes": [
            { "time": 0.0, "pose": { "leftArm": { "elbowFlexion": 10 } } },
            { "time": 1.0, "pose": { "leftArm": { "elbowFlexion": 130 } } }
          ]
        }
      ''');

      expect(controller.pose.leftArm.elbowFlexion, 130.0);
      controller.dispose();
    });
  });
}
