import 'dart:convert';

/// Axis representation for 3D local bone rotations.
enum Axis3D {
  x('x'),
  y('y'),
  z('z');

  final String value;
  const Axis3D(this.value);

  static Axis3D fromString(String val) {
    switch (val.toLowerCase()) {
      case 'x':
        return Axis3D.x;
      case 'y':
        return Axis3D.y;
      case 'z':
      default:
        return Axis3D.z;
    }
  }
}

/// Kinematic configuration for an arm joint (abduction & flexion).
class ArmRigConfig {
  final Axis3D abductionAxis;
  final int abductionSign;
  final Axis3D flexionAxis;
  final int flexionSign;
  final double restElevationDeg;
  final double targetNeutralHangDeg;

  const ArmRigConfig({
    this.abductionAxis = Axis3D.z,
    this.abductionSign = -1,
    this.flexionAxis = Axis3D.x,
    this.flexionSign = 1,
    this.restElevationDeg = 80.0,
    this.targetNeutralHangDeg = 10.0,
  });

  factory ArmRigConfig.fromJson(Map<String, dynamic> json) {
    return ArmRigConfig(
      abductionAxis: Axis3D.fromString(json['abductionAxis']?.toString() ?? 'z'),
      abductionSign: (json['abductionSign'] as num?)?.toInt() ?? -1,
      flexionAxis: Axis3D.fromString(json['flexionAxis']?.toString() ?? 'x'),
      flexionSign: (json['flexionSign'] as num?)?.toInt() ?? 1,
      restElevationDeg: (json['restElevationDeg'] as num?)?.toDouble() ?? 80.0,
      targetNeutralHangDeg: (json['targetNeutralHangDeg'] as num?)?.toDouble() ?? 10.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'abductionAxis': abductionAxis.value,
        'abductionSign': abductionSign,
        'flexionAxis': flexionAxis.value,
        'flexionSign': flexionSign,
        'restElevationDeg': restElevationDeg,
        'targetNeutralHangDeg': targetNeutralHangDeg,
      };
}

/// Kinematic configuration for a single 1-DOF joint (elbow, knee, ankle).
class JointRigConfig {
  final Axis3D axis;
  final int sign;

  const JointRigConfig({
    this.axis = Axis3D.x,
    this.sign = 1,
  });

  factory JointRigConfig.fromJson(Map<String, dynamic> json) {
    return JointRigConfig(
      axis: Axis3D.fromString(json['axis']?.toString() ?? 'x'),
      sign: (json['sign'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toJson() => {
        'axis': axis.value,
        'sign': sign,
      };
}

/// Kinematic configuration for a hip joint (flexion & abduction).
class HipRigConfig {
  final Axis3D flexionAxis;
  final int flexionSign;
  final Axis3D abductionAxis;
  final int abductionSign;

  const HipRigConfig({
    this.flexionAxis = Axis3D.x,
    this.flexionSign = 1,
    this.abductionAxis = Axis3D.z,
    this.abductionSign = 1,
  });

  factory HipRigConfig.fromJson(Map<String, dynamic> json) {
    return HipRigConfig(
      flexionAxis: Axis3D.fromString(json['flexionAxis']?.toString() ?? 'x'),
      flexionSign: (json['flexionSign'] as num?)?.toInt() ?? 1,
      abductionAxis: Axis3D.fromString(json['abductionAxis']?.toString() ?? 'z'),
      abductionSign: (json['abductionSign'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toJson() => {
        'flexionAxis': flexionAxis.value,
        'flexionSign': flexionSign,
        'abductionAxis': abductionAxis.value,
        'abductionSign': abductionSign,
      };
}

/// A complete, strongly-typed rig configuration for any 3D humanoid model.
///
/// Can be loaded from an external JSON asset, created via CLI tool, or defined
/// programmatically in Dart.
class HumanRigProfile {
  final String? modelName;
  final String? detectedRigType;
  final double rotationYOffsetDeg;
  final Map<String, String>? boneNameMapping;
  final ArmRigConfig leftArm;
  final ArmRigConfig rightArm;
  final JointRigConfig leftElbow;
  final JointRigConfig rightElbow;
  final HipRigConfig leftHip;
  final HipRigConfig rightHip;
  final JointRigConfig leftKnee;
  final JointRigConfig rightKnee;
  final JointRigConfig leftAnkle;
  final JointRigConfig rightAnkle;

  const HumanRigProfile({
    this.modelName,
    this.detectedRigType,
    this.rotationYOffsetDeg = 0.0,
    this.boneNameMapping,
    this.leftArm = const ArmRigConfig(),
    this.rightArm = const ArmRigConfig(flexionSign: -1),
    this.leftElbow = const JointRigConfig(sign: 1),
    this.rightElbow = const JointRigConfig(sign: -1),
    this.leftHip = const HipRigConfig(),
    this.rightHip = const HipRigConfig(abductionSign: -1),
    this.leftKnee = const JointRigConfig(sign: -1),
    this.rightKnee = const JointRigConfig(sign: -1),
    this.leftAnkle = const JointRigConfig(sign: 1),
    this.rightAnkle = const JointRigConfig(sign: 1),
  });

  factory HumanRigProfile.fromJson(Map<String, dynamic> json) {
    final meta = json['metadata'] as Map<String, dynamic>?;
    final orient = json['modelOrientation'] as Map<String, dynamic>?;
    final kin = (json['kinematics'] as Map<String, dynamic>?) ?? {};

    return HumanRigProfile(
      modelName: meta?['modelName']?.toString(),
      detectedRigType: meta?['detectedRigType']?.toString(),
      rotationYOffsetDeg: (orient?['rotationYOffsetDeg'] as num?)?.toDouble() ?? 0.0,
      boneNameMapping: (json['boneNameMapping'] as Map<String, dynamic>?)?.map(
        (k, v) => MapEntry(k, v.toString()),
      ),
      leftArm: kin['leftArm'] != null ? ArmRigConfig.fromJson(kin['leftArm'] as Map<String, dynamic>) : const ArmRigConfig(),
      rightArm: kin['rightArm'] != null ? ArmRigConfig.fromJson(kin['rightArm'] as Map<String, dynamic>) : const ArmRigConfig(flexionSign: -1),
      leftElbow: kin['leftElbow'] != null ? JointRigConfig.fromJson(kin['leftElbow'] as Map<String, dynamic>) : const JointRigConfig(sign: 1),
      rightElbow: kin['rightElbow'] != null ? JointRigConfig.fromJson(kin['rightElbow'] as Map<String, dynamic>) : const JointRigConfig(sign: -1),
      leftHip: kin['leftHip'] != null ? HipRigConfig.fromJson(kin['leftHip'] as Map<String, dynamic>) : const HipRigConfig(),
      rightHip: kin['rightHip'] != null ? HipRigConfig.fromJson(kin['rightHip'] as Map<String, dynamic>) : const HipRigConfig(abductionSign: -1),
      leftKnee: kin['leftKnee'] != null ? JointRigConfig.fromJson(kin['leftKnee'] as Map<String, dynamic>) : const JointRigConfig(sign: -1),
      rightKnee: kin['rightKnee'] != null ? JointRigConfig.fromJson(kin['rightKnee'] as Map<String, dynamic>) : const JointRigConfig(sign: -1),
      leftAnkle: kin['leftAnkle'] != null ? JointRigConfig.fromJson(kin['leftAnkle'] as Map<String, dynamic>) : const JointRigConfig(sign: 1),
      rightAnkle: kin['rightAnkle'] != null ? JointRigConfig.fromJson(kin['rightAnkle'] as Map<String, dynamic>) : const JointRigConfig(sign: 1),
    );
  }

  factory HumanRigProfile.fromJsonString(String jsonString) {
    return HumanRigProfile.fromJson(jsonDecode(jsonString) as Map<String, dynamic>);
  }

  Map<String, dynamic> toJson() => {
        'metadata': {
          if (modelName != null) 'modelName': modelName,
          if (detectedRigType != null) 'detectedRigType': detectedRigType,
        },
        'modelOrientation': {
          'rotationYOffsetDeg': rotationYOffsetDeg,
        },
        if (boneNameMapping != null) 'boneNameMapping': boneNameMapping,
        'kinematics': {
          'leftArm': leftArm.toJson(),
          'rightArm': rightArm.toJson(),
          'leftElbow': leftElbow.toJson(),
          'rightElbow': rightElbow.toJson(),
          'leftHip': leftHip.toJson(),
          'rightHip': rightHip.toJson(),
          'leftKnee': leftKnee.toJson(),
          'rightKnee': rightKnee.toJson(),
          'leftAnkle': leftAnkle.toJson(),
          'rightAnkle': rightAnkle.toJson(),
        },
      };

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toJson());
}
