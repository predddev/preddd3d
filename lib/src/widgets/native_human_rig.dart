import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../models/human_pose.dart';
import '../models/rig_profile.dart';

/// Native (Flutter GPU) counterpart of `assets/js/human_3d_renderer.js`.
///
/// Given a rigged `.glb` imported with Flutter Scene, this drives its bones
/// from a [HumanPose] using the exact same kinematics as the web renderer:
///
/// * universal auto-calibration that probes every joint's flexion/
///   abduction axes by temporarily rotating bones and measuring the
///   world-space movement of downstream bones,
/// * character-space quaternion rotations for ball-and-socket joints
///   (shoulders, hips, spine, neck),
/// * calibrated Euler hinges for elbows, knees, ankles and fingers,
/// * natural arm hang-drop from the model's rest pose,
/// * world-space foot grounding so squats never sink or float.
///
/// Coordinate note: Flutter Scene imports glTF under a handedness flip
/// (`scale z = -1` on a synthesized root), so engine world space is
/// `F * glTF world` with `F = diag(1, 1, -1)`. World-space probe targets
/// and character-space quaternions from the JS renderer are conjugated by
/// `F` before use here; local (bone-space) Euler probing is measured
/// directly in engine space, which yields the equivalent axes/signs.
// ── Calibration value types (mirror the JS `cal` object) ────────────────────

class _ArmCal {
  String flexAxis = 'z';
  int flexSign = 1;
  String abdAxis = 'x';
  int abdSign = -1;
  double hangDrop = 0;
}

class _JointCal {
  _JointCal(this.axis, this.sign);

  String axis;
  int sign;
}

class _HipCal {
  String flexAxis = 'x';
  int flexSign = -1;
  String abdAxis = 'z';
  int abdSign = 1;
}

class _RigCal {
  final _ArmCal lArm = _ArmCal();
  final _ArmCal rArm = _ArmCal()..flexSign = -1;
  final _JointCal lElbow = _JointCal('z', 1);
  final _JointCal rElbow = _JointCal('z', -1);
  final _HipCal lHip = _HipCal();
  final _HipCal rHip = _HipCal()..abdSign = -1;
  final _JointCal lKnee = _JointCal('x', -1);
  final _JointCal rKnee = _JointCal('x', -1);
  final _JointCal lAnkle = _JointCal('x', 1);
  final _JointCal rAnkle = _JointCal('x', 1);
  final _JointCal lFingers = _JointCal('x', 1);
  final _JointCal rFingers = _JointCal('x', 1);
  final _JointCal lThumb = _JointCal('z', -1);
  final _JointCal rThumb = _JointCal('z', 1);
}

// ── Bone name aliases (mirror JS BONE_ALIASES) ───────────────────────────────

const Map<String, List<String>> _boneAliases = {
  'Hips': [
    'Hips',
    'mixamorig:Hips',
    'mixamorigHips',
    'pelvis',
    'Pelvis',
    'hip',
    'root',
    'J_Bip_C_Hips',
  ],
  'Spine': [
    'Spine',
    'mixamorig:Spine',
    'mixamorigSpine',
    'spine_01',
    'spine',
    'spine.001',
    'J_Bip_C_Spine',
  ],
  'Spine1': [
    'Spine1',
    'mixamorig:Spine1',
    'mixamorigSpine1',
    'spine_02',
    'chest',
    'spine.002',
    'J_Bip_C_Chest',
  ],
  'Spine2': [
    'Spine2',
    'mixamorig:Spine2',
    'mixamorigSpine2',
    'spine_03',
    'upper_chest',
    'spine.003',
    'J_Bip_C_UpperChest',
  ],
  'Neck': [
    'Neck',
    'mixamorig:Neck',
    'mixamorigNeck',
    'neck_01',
    'neck',
    'neck.001',
    'J_Bip_C_Neck',
  ],
  'Head': ['Head', 'mixamorig:Head', 'mixamorigHead', 'head', 'J_Bip_C_Head'],
  'LeftShoulder': [
    'LeftShoulder',
    'mixamorig:LeftShoulder',
    'mixamorigLeftShoulder',
    'clavicle_l',
    'shoulder.L',
    'J_Bip_L_Shoulder',
  ],
  'LeftArm': [
    'LeftArm',
    'mixamorig:LeftArm',
    'mixamorigLeftArm',
    'upperarm_l',
    'upper_arm.L',
    'arm_l',
    'J_Bip_L_UpperArm',
  ],
  'LeftForeArm': [
    'LeftForeArm',
    'mixamorig:LeftForeArm',
    'mixamorigLeftForeArm',
    'lowerarm_l',
    'forearm.L',
    'forearm_l',
    'J_Bip_L_LowerArm',
  ],
  'LeftHand': [
    'LeftHand',
    'mixamorig:LeftHand',
    'mixamorigLeftHand',
    'hand_l',
    'hand.L',
    'J_Bip_L_Hand',
  ],
  'RightShoulder': [
    'RightShoulder',
    'mixamorig:RightShoulder',
    'mixamorigRightShoulder',
    'clavicle_r',
    'shoulder.R',
    'J_Bip_R_Shoulder',
  ],
  'RightArm': [
    'RightArm',
    'mixamorig:RightArm',
    'mixamorigRightArm',
    'upperarm_r',
    'upper_arm.R',
    'arm_r',
    'J_Bip_R_UpperArm',
  ],
  'RightForeArm': [
    'RightForeArm',
    'mixamorig:RightForeArm',
    'mixamorigRightForeArm',
    'lowerarm_r',
    'forearm.R',
    'forearm_r',
    'J_Bip_R_LowerArm',
  ],
  'RightHand': [
    'RightHand',
    'mixamorig:RightHand',
    'mixamorigRightHand',
    'hand_r',
    'hand.R',
    'J_Bip_R_Hand',
  ],
  'LeftUpLeg': [
    'LeftUpLeg',
    'mixamorig:LeftUpLeg',
    'mixamorigLeftUpLeg',
    'thigh_l',
    'thigh.L',
    'upperleg_l',
    'J_Bip_L_UpperLeg',
  ],
  'LeftLeg': [
    'LeftLeg',
    'mixamorig:LeftLeg',
    'mixamorigLeftLeg',
    'calf_l',
    'shin.L',
    'lowerleg_l',
    'J_Bip_L_LowerLeg',
  ],
  'LeftFoot': [
    'LeftFoot',
    'mixamorig:LeftFoot',
    'mixamorigLeftFoot',
    'foot_l',
    'foot.L',
    'J_Bip_L_Foot',
  ],
  'LeftToeBase': [
    'LeftToeBase',
    'mixamorig:LeftToeBase',
    'mixamorigLeftToeBase',
    'LeftToe_End',
    'toe_l',
    'toe.L',
    'ball_l',
    'J_Bip_L_ToeBase',
  ],
  'RightUpLeg': [
    'RightUpLeg',
    'mixamorig:RightUpLeg',
    'mixamorigRightUpLeg',
    'thigh_r',
    'thigh.R',
    'upperleg_r',
    'J_Bip_R_UpperLeg',
  ],
  'RightLeg': [
    'RightLeg',
    'mixamorig:RightLeg',
    'mixamorigRightLeg',
    'calf_r',
    'shin.R',
    'lowerleg_r',
    'J_Bip_R_LowerLeg',
  ],
  'RightFoot': [
    'RightFoot',
    'mixamorig:RightFoot',
    'mixamorigRightFoot',
    'foot_r',
    'foot.R',
    'J_Bip_R_Foot',
  ],
  'RightToeBase': [
    'RightToeBase',
    'mixamorig:RightToeBase',
    'mixamorigRightToeBase',
    'RightToe_End',
    'toe_r',
    'toe.R',
    'ball_r',
    'J_Bip_R_ToeBase',
  ],
};

const List<String> _requiredBones = [
  'Hips',
  'Spine',
  'Neck',
  'Head',
  'LeftArm',
  'LeftForeArm',
  'LeftHand',
  'RightArm',
  'RightForeArm',
  'RightHand',
  'LeftUpLeg',
  'LeftLeg',
  'LeftFoot',
  'RightUpLeg',
  'RightLeg',
  'RightFoot',
];

double _deg2rad(double deg) => deg * math.pi / 180.0;
double _rad2deg(double rad) => rad * 180.0 / math.pi;

/// glTF forward (+Z) expressed in Flutter Scene engine world space.
final vm.Vector3 _forwardE = vm.Vector3(0, 0, -1);

int _axisIndex(String axis) => axis == 'x' ? 0 : (axis == 'y' ? 1 : 2);
String _axisName(int i) => i == 0 ? 'x' : (i == 1 ? 'y' : 'z');

vm.Quaternion _axisAngle(vm.Vector3 axis, double rad) =>
    vm.Quaternion.axisAngle(axis, rad);

vm.Quaternion _quatFromEulerXyz(vm.Vector3 e) =>
    _axisAngle(vm.Vector3(1, 0, 0), e.x) *
    _axisAngle(vm.Vector3(0, 1, 0), e.y) *
    _axisAngle(vm.Vector3(0, 0, 1), e.z);

/// Decomposes [q] into a three.js-style `XYZ` Euler triple (radians).
vm.Vector3 _eulerXyzFromQuat(vm.Quaternion q) {
  final rx = q.rotate(vm.Vector3(1, 0, 0));
  final ry = q.rotate(vm.Vector3(0, 1, 0));
  final rz = q.rotate(vm.Vector3(0, 0, 1));
  final y = math.asin(rz.x.clamp(-1.0, 1.0));
  final x = math.atan2(-rz.y, rz.z);
  final z = math.atan2(-ry.x, rx.x);
  return vm.Vector3(x, y, z);
}

/// Conjugates a glTF-space quaternion into engine space (`F q F^-1`).
vm.Quaternion _engineQuat(vm.Quaternion gltf) =>
    vm.Quaternion(-gltf.x, -gltf.y, gltf.z, gltf.w).normalized();

class NativeHumanRig {
  NativeHumanRig._(this.holder);

  /// Wrapper node to add to the scene; carries centering/grounding offsets.
  final Node holder;

  final _RigCal _cal = _RigCal();
  final List<Node> _allNodes = [];
  final Map<String, Node> _exact = {};
  final Map<String, String> _extraAliases = {};
  final Map<Node, vm.Matrix4> _initialLocal = {};
  final Map<Node, vm.Vector3> _initialPos = {};
  final Map<Node, vm.Vector3> _initialScale = {};
  final Map<Node, vm.Vector3> _initialEuler = {};
  final Map<Node, vm.Matrix4> _restParentWorld = {};
  final Map<String, double> _restFootYs = {};
  vm.Vector3 _restHolderPos = vm.Vector3.zero();

  /// Imports [glbBytes], calibrates the rig (companion rig profile when
  /// given, otherwise probing — same precedence as the web renderer) and
  /// returns ready-to-pose rig. A programmatic [programmaticProfile]
  /// overrides both the file profile and auto-calibration.
  static Future<NativeHumanRig> load(
    Uint8List glbBytes, {
    HumanRigProfile? fileProfile,
    HumanRigProfile? programmaticProfile,
  }) async {
    final imported = await Node.fromGlbBytes(
      glbBytes,
      onWarning: (warning) =>
          debugPrint('[predd3d] glTF import warning: $warning'),
    );
    final rig = NativeHumanRig._(Node(name: 'predd3d_model'));
    rig.holder.add(imported);
    rig._collectAll();
    rig._captureInitial();

    // Auto-center and ground the model (engine-space mirror of the JS
    // Box3 centering: x/y identical, z negated by the import flip).
    final bounds = imported.combinedWorldBounds;
    if (bounds != null) {
      final center = bounds.center;
      rig.holder.position = vm.Vector3(-center.x, -bounds.min.y, -center.z);
    }
    rig._restHolderPos = rig.holder.position.clone();

    if (fileProfile != null) {
      rig._applyProfile(fileProfile);
    } else {
      rig._calibrateModel();
    }
    if (programmaticProfile != null) {
      rig._applyProfile(programmaticProfile);
    }

    rig._cacheRestWorldTransforms();
    rig._calibrateFingers();
    rig._validate();
    rig.applyNeutralStance();
    return rig;
  }

  // ── Tree / initial transforms ─────────────────────────────────────────────

  void _collectAll() {
    void visit(Node node) {
      _allNodes.add(node);
      _exact.putIfAbsent(node.name, () => node);
      for (final child in node.children) {
        visit(child);
      }
    }

    visit(holder);
  }

  void _captureInitial() {
    final translation = vm.Vector3.zero();
    final rotation = vm.Quaternion.identity();
    final scale = vm.Vector3.zero();
    for (final node in _allNodes) {
      final local = node.localTransform.clone();
      _initialLocal[node] = local;
      local.decompose(translation, rotation, scale);
      _initialPos[node] = translation.clone();
      _initialScale[node] = scale.clone();
      _initialEuler[node] = _eulerXyzFromQuat(rotation.clone());
    }
  }

  Node? _bone(String canonical) {
    final names = <String>[
      if (_extraAliases[canonical] != null) _extraAliases[canonical]!,
      ...(_boneAliases[canonical] ?? [canonical]),
    ];
    for (final name in names) {
      final node = _exact[name];
      if (node != null) return node;
    }
    for (final node in _allNodes) {
      final lower = node.name.toLowerCase();
      for (final name in names) {
        final c = name.toLowerCase();
        if (lower == c || lower.endsWith(':$c') || lower == 'mixamorig$c') {
          return node;
        }
      }
    }
    return null;
  }

  vm.Vector3 _worldPos(Node node) => node.globalTransform.getTranslation();

  void _resetBones() {
    _initialLocal.forEach((node, local) {
      if (identical(node, holder)) return;
      node.localTransform = local.clone();
    });
  }

  void _cacheRestWorldTransforms() {
    _resetBones();
    holder.position = _restHolderPos.clone();
    _restParentWorld.clear();
    for (final node in _allNodes) {
      final parent = node.parent;
      if (parent != null) {
        _restParentWorld[node] = parent.globalTransform.clone();
      }
    }
    _restFootYs.clear();
    for (final key in [
      'LeftFoot',
      'RightFoot',
      'LeftToeBase',
      'RightToeBase',
    ]) {
      final bone = _bone(key);
      if (bone != null) {
        _restFootYs[key] = _worldPos(bone).y;
      }
    }
  }

  // ── Local Euler helpers ───────────────────────────────────────────────────

  void _setBoneEuler(Node bone, vm.Vector3 euler) {
    bone.localTransform = vm.Matrix4.compose(
      _initialPos[bone]!,
      _quatFromEulerXyz(euler),
      _initialScale[bone]!,
    );
  }

  void _setBoneEulerDelta(Node bone, int axis, double delta) {
    final e = _initialEuler[bone]!.clone();
    e[axis] += delta;
    _setBoneEuler(bone, e);
  }

  void _restoreBone(Node bone) {
    bone.localTransform = _initialLocal[bone]!.clone();
  }

  // ── Character-space rotations (ball-and-socket joints) ────────────────────

  void _applyCharSpaceRotation(Node? bone, vm.Quaternion qGltf) {
    if (bone == null) return;
    final parentWorld = _restParentWorld[bone];
    if (parentWorld == null) return;

    final p3 = parentWorld.getRotation();
    final p3Inv = vm.Matrix3.identity()..copyInverse(p3);
    final rEngine = vm.Matrix4.compose(
      vm.Vector3.zero(),
      _engineQuat(qGltf),
      vm.Vector3.all(1),
    ).getRotation();
    final l0Rot = _initialLocal[bone]!.getRotation();
    final result3 = p3Inv * rEngine * p3 * l0Rot;

    final m = vm.Matrix4.identity()..setRotation(result3);
    final q = vm.Quaternion.identity();
    m.decompose(vm.Vector3.zero(), q, vm.Vector3.all(1));
    bone.localTransform = vm.Matrix4.compose(
      _initialPos[bone]!,
      q.normalized(),
      _initialScale[bone]!,
    );
  }

  // ── Rig profiles ──────────────────────────────────────────────────────────

  void _applyProfile(HumanRigProfile profile) {
    if (profile.boneNameMapping != null) {
      _extraAliases.addAll(profile.boneNameMapping!);
    }
    holder.rotation = _axisAngle(
      vm.Vector3(0, 1, 0),
      -_deg2rad(profile.rotationYOffsetDeg),
    );

    void arm(_ArmCal cal, ArmRigConfig cfg) {
      cal.flexAxis = cfg.flexionAxis.value;
      cal.flexSign = cfg.flexionSign;
      cal.abdAxis = cfg.abductionAxis.value;
      cal.abdSign = cfg.abductionSign;
      cal.hangDrop = _deg2rad(
        math.max(0.0, cfg.restElevationDeg - cfg.targetNeutralHangDeg),
      );
    }

    void hip(_HipCal cal, HipRigConfig cfg) {
      cal.flexAxis = cfg.flexionAxis.value;
      cal.flexSign = cfg.flexionSign;
      cal.abdAxis = cfg.abductionAxis.value;
      cal.abdSign = cfg.abductionSign;
    }

    void joint(_JointCal cal, JointRigConfig cfg) {
      cal.axis = cfg.axis.value;
      cal.sign = cfg.sign;
    }

    arm(_cal.lArm, profile.leftArm);
    arm(_cal.rArm, profile.rightArm);
    hip(_cal.lHip, profile.leftHip);
    hip(_cal.rHip, profile.rightHip);
    joint(_cal.lElbow, profile.leftElbow);
    joint(_cal.rElbow, profile.rightElbow);
    joint(_cal.lKnee, profile.leftKnee);
    joint(_cal.rKnee, profile.rightKnee);
    joint(_cal.lAnkle, profile.leftAnkle);
    joint(_cal.rAnkle, profile.rightAnkle);
  }

  /// Re-applies a programmatic profile after load (mirrors JS
  /// `window.applyRigProfile`): overrides calibration, re-caches rest
  /// transforms + finger calibration, then the caller re-applies the pose.
  void applyProgrammaticProfile(HumanRigProfile profile) {
    _applyProfile(profile);
    _cacheRestWorldTransforms();
    _calibrateFingers();
    _validate();
  }

  // ── Universal auto-calibration (probing) ──────────────────────────────────

  vm.Vector3 _probeAxis(Node bone, Node downstream, int axis) {
    final before = _worldPos(downstream);
    _setBoneEulerDelta(bone, axis, 0.15);
    final after = _worldPos(downstream);
    _restoreBone(bone);
    return after - before;
  }

  ({String axis, int sign}) _probeBestAxis(
    Node bone,
    Node downstream,
    vm.Vector3 targetDir,
  ) {
    var bestAx = 0;
    var bestSign = 1;
    var bestDot = -double.infinity;
    for (var ax = 0; ax < 3; ax++) {
      final d = _probeAxis(bone, downstream, ax);
      final dot = d.dot(targetDir);
      if (dot > bestDot) {
        bestDot = dot;
        bestAx = ax;
        bestSign = 1;
      }
      if (-dot > bestDot) {
        bestDot = -dot;
        bestAx = ax;
        bestSign = -1;
      }
    }
    return (axis: _axisName(bestAx), sign: bestSign);
  }

  void _calibrateModel() {
    // Auto-facing: JS rotates the glTF root by PI when toe.z < foot.z;
    // engine z is negated, so the equivalent test is toe.z > foot.z.
    final lFoot = _bone('LeftFoot');
    final lToe = _bone('LeftToeBase');
    if (lFoot != null && lToe != null) {
      final footPos = _worldPos(lFoot);
      final toePos = _worldPos(lToe);
      if (toePos.z > footPos.z) {
        holder.rotation = _axisAngle(vm.Vector3(0, 1, 0), math.pi);
      }
    }
    _cacheRestWorldTransforms();

    // Arms: flexion/abduction axes + rest hang angle.
    _calibrateArm('Left', _cal.lArm);
    _calibrateArm('Right', _cal.rArm);

    // Elbows: hang the arm first, then probe for the forward hinge.
    final lArm = _bone('LeftArm');
    final lForeArm = _bone('LeftForeArm');
    final lHand = _bone('LeftHand') ?? lForeArm;
    if (lArm != null && lForeArm != null && lHand != null) {
      _applyCharSpaceRotation(
        lArm,
        _axisAngle(vm.Vector3(0, 0, 1), -_cal.lArm.hangDrop),
      );
      final r = _probeBestAxis(lForeArm, lHand, _forwardE);
      _cal.lElbow.axis = r.axis;
      _cal.lElbow.sign = r.sign;
      _resetBones();
    }
    final rArm = _bone('RightArm');
    final rForeArm = _bone('RightForeArm');
    final rHand = _bone('RightHand') ?? rForeArm;
    if (rArm != null && rForeArm != null && rHand != null) {
      _applyCharSpaceRotation(
        rArm,
        _axisAngle(vm.Vector3(0, 0, 1), _cal.rArm.hangDrop),
      );
      final r = _probeBestAxis(rForeArm, rHand, _forwardE);
      _cal.rElbow.axis = r.axis;
      _cal.rElbow.sign = r.sign;
      _resetBones();
    }

    // Hips & thighs.
    _calibrateHip('Left', _cal.lHip);
    _calibrateHip('Right', _cal.rHip);

    // Knees (bend moves foot backward: glTF -Z → engine +Z).
    final lLeg = _bone('LeftLeg');
    final rLeg = _bone('RightLeg');
    final rFoot = _bone('RightFoot');
    if (lLeg != null && lFoot != null) {
      final r = _probeBestAxis(lLeg, lFoot, vm.Vector3(0, 0, 1));
      _cal.lKnee.axis = r.axis;
      _cal.lKnee.sign = r.sign;
    }
    if (rLeg != null && rFoot != null) {
      final r = _probeBestAxis(rLeg, rFoot, vm.Vector3(0, 0, 1));
      _cal.rKnee.axis = r.axis;
      _cal.rKnee.sign = r.sign;
    }

    // Ankles (dorsiflexion moves toes upward).
    final rToe = _bone('RightToeBase');
    if (lFoot != null && lToe != null) {
      final r = _probeBestAxis(lFoot, lToe, vm.Vector3(0, 1, 0));
      _cal.lAnkle.axis = r.axis;
      _cal.lAnkle.sign = r.sign;
    }
    if (rFoot != null && rToe != null) {
      final r = _probeBestAxis(rFoot, rToe, vm.Vector3(0, 1, 0));
      _cal.rAnkle.axis = r.axis;
      _cal.rAnkle.sign = r.sign;
    }
  }

  void _calibrateArm(String side, _ArmCal cal) {
    final arm = _bone('${side}Arm');
    final foreArm = _bone('${side}ForeArm');
    final hand = _bone('${side}Hand') ?? foreArm;
    if (arm == null || hand == null) return;

    final dispersed = [
      _probeAxis(arm, hand, 0),
      _probeAxis(arm, hand, 1),
      _probeAxis(arm, hand, 2),
    ];
    final axes = ['x', 'y', 'z'];
    final forward = _forwardE;
    var flexAxis = 0;
    var maxForward = -1.0;
    for (var i = 0; i < 3; i++) {
      final f = dispersed[i].dot(forward).abs();
      if (f > maxForward) {
        maxForward = f;
        flexAxis = i;
      }
    }
    cal.flexAxis = axes[flexAxis];
    cal.flexSign = dispersed[flexAxis].dot(forward) > 0 ? 1 : -1;

    var abdAxis = (flexAxis + 1) % 3;
    var maxFrontal = -1.0;
    for (var i = 0; i < 3; i++) {
      if (i == flexAxis) continue;
      final f = math.sqrt(
        dispersed[i].x * dispersed[i].x + dispersed[i].y * dispersed[i].y,
      );
      if (f > maxFrontal) {
        maxFrontal = f;
        abdAxis = i;
      }
    }
    cal.abdAxis = axes[abdAxis];
    cal.abdSign = dispersed[abdAxis].y > 0 ? 1 : -1;

    final armPos = _worldPos(arm);
    final upperEnd = _worldPos(foreArm ?? hand);
    final dir = upperEnd - armPos;
    final restAngle = math.atan2(dir.x.abs(), math.max(-dir.y, 0.001));
    cal.hangDrop = math.max(0.0, restAngle - _deg2rad(10));
  }

  void _calibrateHip(String side, _HipCal cal) {
    final upLeg = _bone('${side}UpLeg');
    final leg = _bone('${side}Leg');
    if (upLeg == null || leg == null) return;
    final fwd = _probeBestAxis(upLeg, leg, _forwardE);
    cal.flexAxis = fwd.axis;
    cal.flexSign = fwd.sign;
    final out = _probeBestAxis(
      upLeg,
      leg,
      vm.Vector3(side == 'Left' ? 1 : -1, 0, 0),
    );
    cal.abdAxis = out.axis;
    cal.abdSign = out.sign;
  }

  void _calibrateFingers() {
    _resetBones();
    holder.position = _restHolderPos.clone();
    const delta = 0.25;
    for (final side in ['Left', 'Right']) {
      final arm = _bone('${side}Arm');
      final elbow = _bone('${side}ForeArm');
      final idx1 = _bone('${side}HandIndex1') ?? _bone('${side}HandIndex');
      final idx3 = _bone('${side}HandIndex3') ?? _bone('${side}HandIndex2');
      if (idx1 == null || idx3 == null) continue;

      var isTPose = false;
      if (arm != null && elbow != null) {
        final aP = _worldPos(arm);
        final eP = _worldPos(elbow);
        final d = eP - aP;
        final deg = _rad2deg(math.atan2(d.x.abs(), math.max(-d.y, 0.001)));
        isTPose = deg > 60;
      }

      var bestAx = 2;
      var bestSign = 1;
      var bestScore = -double.infinity;
      for (var ax = 0; ax < 3; ax++) {
        final p0 = _worldPos(idx3);
        _setBoneEulerDelta(idx1, ax, delta);
        final p1 = _worldPos(idx3);
        _restoreBone(idx1);
        final diff = p1 - p0;
        final score = isTPose ? -diff.y : (side == 'Left' ? -diff.x : diff.x);
        if (score.abs() > bestScore) {
          bestScore = score.abs();
          bestAx = ax;
          bestSign = score >= 0 ? 1 : -1;
        }
      }
      final fingerCal = side == 'Left' ? _cal.lFingers : _cal.rFingers;
      fingerCal.axis = _axisName(bestAx);
      fingerCal.sign = bestSign;

      // Thumb: curl toward pinky across the palm.
      final t1 = _bone('${side}HandThumb1');
      final t3 = _bone('${side}HandThumb3') ?? _bone('${side}HandThumb2');
      final p1 = _bone('${side}HandPinky1');
      if (t1 != null && t3 != null && p1 != null) {
        final pinkyPos = _worldPos(p1);
        final thumbPos = _worldPos(t3);
        final toPinky = (pinkyPos - thumbPos).normalized();
        var tAx = 2;
        var tSign = 1;
        var tBest = -double.infinity;
        for (var ax = 0; ax < 3; ax++) {
          final tp0 = _worldPos(t3);
          _setBoneEulerDelta(t1, ax, delta);
          final tp1 = _worldPos(t3);
          _restoreBone(t1);
          final score = (tp1 - tp0).dot(toPinky);
          if (score.abs() > tBest) {
            tBest = score.abs();
            tAx = ax;
            tSign = score >= 0 ? 1 : -1;
          }
        }
        final thumbCal = side == 'Left' ? _cal.lThumb : _cal.rThumb;
        thumbCal.axis = _axisName(tAx);
        thumbCal.sign = tSign;
      }
    }
    _resetBones();
  }

  void _validate() {
    final missing = <String>[];
    final matched = <String, String>{};
    for (final name in _requiredBones) {
      final bone = _bone(name);
      if (bone != null) {
        matched[name] = bone.name;
      } else {
        missing.add(name);
      }
    }
    if (missing.isEmpty) {
      debugPrint(
        '[predd3d] ✅ RIG VERIFICATION PASSED: '
        '${matched.length}/${_requiredBones.length}',
      );
    } else {
      debugPrint('[predd3d] ⚠️ RIG INCOMPLETE: missing bones: $missing');
    }
  }

  // ── Pose application (mirror of JS applyPose) ─────────────────────────────

  void applyNeutralStance() {
    _resetBones();
    holder.position = _restHolderPos.clone();
    _applyCharSpaceRotation(
      _bone('LeftArm'),
      _axisAngle(vm.Vector3(0, 0, 1), -_cal.lArm.hangDrop),
    );
    _applyCharSpaceRotation(
      _bone('RightArm'),
      _axisAngle(vm.Vector3(0, 0, 1), _cal.rArm.hangDrop),
    );
  }

  void applyPose(HumanPose pose) {
    _resetBones();
    holder.position = _restHolderPos.clone();

    // Spine & neck.
    final spine = pose.spine;
    _applyCharSpaceRotation(
      _bone('Spine'),
      _axisAngle(vm.Vector3(0, 1, 0), _deg2rad(spine.lowerRotation)) *
          _axisAngle(vm.Vector3(1, 0, 0), _deg2rad(spine.lowerFlexion)) *
          _axisAngle(vm.Vector3(0, 0, -1), _deg2rad(spine.lowerLateralBend)),
    );
    _applyCharSpaceRotation(
      _bone('Spine1') ?? _bone('Spine2'),
      _axisAngle(vm.Vector3(0, 1, 0), _deg2rad(spine.midRotation * 0.6)) *
          _axisAngle(vm.Vector3(1, 0, 0), _deg2rad(spine.midFlexion * 0.6)) *
          _axisAngle(
            vm.Vector3(0, 0, -1),
            _deg2rad(spine.midLateralBend * 0.6),
          ),
    );
    _applyCharSpaceRotation(
      _bone('Neck') ?? _bone('Head'),
      _axisAngle(vm.Vector3(0, 1, 0), _deg2rad(spine.neckRotation)) *
          _axisAngle(vm.Vector3(1, 0, 0), _deg2rad(spine.neckFlexion)) *
          _axisAngle(vm.Vector3(0, 0, -1), _deg2rad(spine.neckLateralBend)),
    );

    _applyArm('Left', pose.leftArm, _cal.lArm, _cal.lElbow);
    _applyArm('Right', pose.rightArm, _cal.rArm, _cal.rElbow);
    _applyLeg('Left', pose.leftLeg);
    _applyLeg('Right', pose.rightLeg);

    // World-space floor grounding: shift holder so the lowest foot/toe
    // stays exactly at its rest height.
    var minDeltaY = double.infinity;
    for (final key in [
      'LeftFoot',
      'RightFoot',
      'LeftToeBase',
      'RightToeBase',
    ]) {
      final bone = _bone(key);
      final restY = _restFootYs[key];
      if (bone != null && restY != null) {
        final delta = _worldPos(bone).y - restY;
        if (delta < minDeltaY) minDeltaY = delta;
      }
    }
    final pos = _restHolderPos.clone();
    if (minDeltaY.isFinite) {
      pos.y = _restHolderPos.y - minDeltaY;
    }
    // Squat balance shift backward (glTF -Z → engine +Z).
    final minKnee = math.min(
      pose.leftLeg.kneeFlexion,
      pose.rightLeg.kneeFlexion,
    );
    if (minKnee > 10) {
      pos.z =
          _restHolderPos.z +
          math.sin(_deg2rad(math.min(minKnee, 110)) * 0.5) * 0.14;
    }
    holder.position = pos;
  }

  void _applyArm(String side, ArmPose arm, _ArmCal armCal, _JointCal elbowCal) {
    final isLeft = side == 'Left';
    final flexRad = _deg2rad(arm.shoulderFlexion);
    final abdRad = _deg2rad(arm.shoulderAbduction);
    final rotRad = _deg2rad(arm.shoulderRotation);

    final qArm = isLeft
        ? _axisAngle(vm.Vector3(-1, 0, 0), flexRad) *
              _axisAngle(vm.Vector3(0, 0, 1), abdRad - armCal.hangDrop) *
              _axisAngle(vm.Vector3(0, 1, 0), rotRad)
        : _axisAngle(vm.Vector3(-1, 0, 0), flexRad) *
              _axisAngle(vm.Vector3(0, 0, -1), abdRad - armCal.hangDrop) *
              _axisAngle(vm.Vector3(0, -1, 0), rotRad);
    _applyCharSpaceRotation(_bone('${side}Arm'), qArm);

    // Elbow hinge + forearm pronation (local Euler, as in JS).
    final foreArm = _bone('${side}ForeArm');
    if (foreArm != null) {
      final e = _initialEuler[foreArm]!.clone();
      e[_axisIndex(elbowCal.axis)] +=
          elbowCal.sign * _deg2rad(arm.elbowFlexion);
      e.y += (isLeft ? 1 : -1) * _deg2rad(arm.forearmRotation);
      _setBoneEuler(foreArm, e);
    }

    // Wrist.
    final hand = _bone('${side}Hand');
    if (hand != null) {
      final e = _initialEuler[hand]!.clone();
      e.x += (isLeft ? -1 : 1) * _deg2rad(arm.hand.wristFlexion);
      e.z += (isLeft ? 1 : -1) * _deg2rad(arm.hand.wristDeviation);
      _setBoneEuler(hand, e);
    }
    _applyFingers(side, arm.hand);
  }

  void _applyLeg(String side, LegPose leg) {
    final isLeft = side == 'Left';
    final kneeCal = isLeft ? _cal.lKnee : _cal.rKnee;
    final ankleCal = isLeft ? _cal.lAnkle : _cal.rAnkle;

    final qHip = isLeft
        ? _axisAngle(vm.Vector3(-1, 0, 0), _deg2rad(leg.hipFlexion)) *
              _axisAngle(vm.Vector3(0, 0, 1), _deg2rad(leg.hipAbduction)) *
              _axisAngle(vm.Vector3(0, 1, 0), _deg2rad(leg.hipRotation))
        : _axisAngle(vm.Vector3(-1, 0, 0), _deg2rad(leg.hipFlexion)) *
              _axisAngle(vm.Vector3(0, 0, -1), _deg2rad(leg.hipAbduction)) *
              _axisAngle(vm.Vector3(0, -1, 0), _deg2rad(leg.hipRotation));
    // Character-space hip rotation (hipCal axes are calibrated for parity
    // with the JS cal object but, as in JS, are not consumed here).
    _applyCharSpaceRotation(_bone('${side}UpLeg'), qHip);

    final shin = _bone('${side}Leg');
    if (shin != null) {
      final e = _initialEuler[shin]!.clone();
      e[_axisIndex(kneeCal.axis)] += kneeCal.sign * _deg2rad(leg.kneeFlexion);
      _setBoneEuler(shin, e);
    }

    final foot = _bone('${side}Foot');
    if (foot != null) {
      final e = _initialEuler[foot]!.clone();
      e[_axisIndex(ankleCal.axis)] +=
          ankleCal.sign * _deg2rad(leg.ankleFlexion);
      e.z += (isLeft ? 1 : -1) * _deg2rad(leg.footRotation);
      _setBoneEuler(foot, e);
    }
  }

  void _applyFingers(String side, HandPose handData) {
    final fingerCal = side == 'Left' ? _cal.lFingers : _cal.rFingers;
    final thumbCal = side == 'Left' ? _cal.lThumb : _cal.rThumb;

    final fingers = <String, FingerPose>{
      'Thumb': handData.thumb,
      'Index': handData.index,
      'Middle': handData.middle,
      'Ring': handData.ring,
      'Pinky': handData.pinky,
    };
    for (final entry in fingers.entries) {
      final fName = entry.key;
      final fData = entry.value;
      final isThumb = fName == 'Thumb';
      final cal = isThumb ? thumbCal : fingerCal;
      final ax = _axisIndex(cal.axis);

      final b1 =
          _bone(
            '${side}Hand$fName'
            '1',
          ) ??
          _bone('${side}Hand$fName');
      if (b1 != null) {
        _setBoneEulerDelta(b1, ax, cal.sign * _deg2rad(fData.mcpFlexion));
      }
      final b2 = _bone(
        '${side}Hand$fName'
        '2',
      );
      if (b2 != null) {
        _setBoneEulerDelta(b2, ax, cal.sign * _deg2rad(fData.pipFlexion));
      }
      final b3 = _bone(
        '${side}Hand$fName'
        '3',
      );
      if (b3 != null) {
        _setBoneEulerDelta(b3, ax, cal.sign * _deg2rad(fData.dipFlexion));
      }
    }
  }
}
