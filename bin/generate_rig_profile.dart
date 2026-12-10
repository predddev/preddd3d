import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// CLI Tool to generate an editable Rig Profile for any humanoid `.glb` model.
///
/// Has ZERO external dependencies (uses standard Dart SDK only).
///
/// Usage:
///   `dart run bin/generate_rig_profile.dart <path/to/model.glb> [output/path/rig_profile.json]`
///
/// Example:
///   `dart run bin/generate_rig_profile.dart example/assets/models/human_male.glb`
void main(List<String> args) {
  if (args.isEmpty) {
    stdout.writeln('===============================================================');
    stdout.writeln(' predd3d Rig Profile Generator');
    stdout.writeln(' Analyzes any humanoid .glb model and creates an editable rig profile.');
    stdout.writeln('===============================================================');
    stdout.writeln('Usage:');
    stdout.writeln('  dart run bin/generate_rig_profile.dart <path/to/model.glb> [output_file.json]');
    stdout.writeln('\nExample:');
    stdout.writeln('  dart run bin/generate_rig_profile.dart example/assets/models/human_male.glb');
    exit(1);
  }

  final glbPath = args[0];
  final glbFile = File(glbPath);
  if (!glbFile.existsSync()) {
    stderr.writeln('Error: File not found at "$glbPath"');
    exit(1);
  }

  stdout.writeln('Analyzing 3D Model: $glbPath...');
  final profile = analyzeGlbRig(glbFile);

  final outputPath = args.length > 1
      ? args[1]
      : glbPath.replaceAll(RegExp(r'\.glb$', caseSensitive: false), '_rig.json');

  final encoder = const JsonEncoder.withIndent('  ');
  File(outputPath).writeAsStringSync(encoder.convert(profile));

  stdout.writeln('\n✅ Rig profile successfully generated!');
  stdout.writeln('📁 Saved to: $outputPath');
  stdout.writeln('\n💡 You or an AI can now inspect or customize this file to fine-tune joint behaviors.');
  stdout.writeln('   If this file is present alongside the model, predd3d will automatically load it.');
  stdout.writeln('   If deleted or absent, predd3d will use its built-in auto-detection.');
}

class Vec3 {
  final double x, y, z;
  const Vec3(this.x, this.y, this.z);
  static const zero = Vec3(0, 0, 0);

  Vec3 operator -(Vec3 other) => Vec3(x - other.x, y - other.y, z - other.z);
  Vec3 operator +(Vec3 other) => Vec3(x + other.x, y + other.y, z + other.z);
  double dot(Vec3 other) => x * other.x + y * other.y + z * other.z;
  double length() => math.sqrt(x * x + y * y + z * z);
}

class Mat4 {
  final Float64List storage = Float64List(16);

  Mat4() {
    storage[0] = 1.0;
    storage[5] = 1.0;
    storage[10] = 1.0;
    storage[15] = 1.0;
  }

  void setFromTRS(Vec3 t, List<double> eulerXYZ, Vec3 s) {
    final cx = math.cos(eulerXYZ[0]), sx = math.sin(eulerXYZ[0]);
    final cy = math.cos(eulerXYZ[1]), sy = math.sin(eulerXYZ[1]);
    final cz = math.cos(eulerXYZ[2]), sz = math.sin(eulerXYZ[2]);

    final ae = cx * cz, af = cx * sz, be = sx * cz, bf = sx * sz;

    storage[0] = (cy * cz) * s.x;
    storage[4] = (-cy * sz) * s.y;
    storage[8] = sy * s.z;
    storage[12] = t.x;

    storage[1] = (af + be * sy) * s.x;
    storage[5] = (ae - bf * sy) * s.y;
    storage[9] = (-sx * cy) * s.z;
    storage[13] = t.y;

    storage[2] = (bf - ae * sy) * s.x;
    storage[6] = (be + af * sy) * s.y;
    storage[10] = (cx * cy) * s.z;
    storage[14] = t.z;

    storage[3] = 0.0;
    storage[7] = 0.0;
    storage[11] = 0.0;
    storage[15] = 1.0;
  }

  void multiply(Mat4 b) {
    final a00 = storage[0], a01 = storage[1], a02 = storage[2], a03 = storage[3];
    final a10 = storage[4], a11 = storage[5], a12 = storage[6], a13 = storage[7];
    final a20 = storage[8], a21 = storage[9], a22 = storage[10], a23 = storage[11];
    final a30 = storage[12], a31 = storage[13], a32 = storage[14], a33 = storage[15];

    final b0 = b.storage[0], b1 = b.storage[1], b2 = b.storage[2], b3 = b.storage[3];
    storage[0] = b0 * a00 + b1 * a10 + b2 * a20 + b3 * a30;
    storage[1] = b0 * a01 + b1 * a11 + b2 * a21 + b3 * a31;
    storage[2] = b0 * a02 + b1 * a12 + b2 * a22 + b3 * a32;
    storage[3] = b0 * a03 + b1 * a13 + b2 * a23 + b3 * a33;

    final b4 = b.storage[4], b5 = b.storage[5], b6 = b.storage[6], b7 = b.storage[7];
    storage[4] = b4 * a00 + b5 * a10 + b6 * a20 + b7 * a30;
    storage[5] = b4 * a01 + b5 * a11 + b6 * a21 + b7 * a31;
    storage[6] = b4 * a02 + b5 * a12 + b6 * a22 + b7 * a32;
    storage[7] = b4 * a03 + b5 * a13 + b6 * a23 + b7 * a33;

    final b8 = b.storage[8], b9 = b.storage[9], b10 = b.storage[10], b11 = b.storage[11];
    storage[8] = b8 * a00 + b9 * a10 + b10 * a20 + b11 * a30;
    storage[9] = b8 * a01 + b9 * a11 + b10 * a21 + b11 * a31;
    storage[10] = b8 * a02 + b9 * a12 + b10 * a22 + b11 * a32;
    storage[11] = b8 * a03 + b9 * a13 + b10 * a23 + b11 * a33;

    final b12 = b.storage[12], b13 = b.storage[13], b14 = b.storage[14], b15 = b.storage[15];
    storage[12] = b12 * a00 + b13 * a10 + b14 * a20 + b15 * a30;
    storage[13] = b12 * a01 + b13 * a11 + b14 * a21 + b15 * a31;
    storage[14] = b12 * a02 + b13 * a12 + b14 * a22 + b15 * a32;
    storage[15] = b12 * a03 + b13 * a13 + b14 * a23 + b15 * a33;
  }

  Vec3 getTranslation() => Vec3(storage[12], storage[13], storage[14]);
}

List<double> _quatToEulerXYZ(List<double> q) {
  final x = q[0], y = q[1], z = q[2], w = q[3];
  final x2 = x + x, y2 = y + y, z2 = z + z;
  final xx = x * x2, xy = x * y2, xz = x * z2;
  final yy = y * y2, yz = y * z2, zz = z * z2;
  final wx = w * x2, wy = w * y2, wz = w * z2;

  final m11 = 1.0 - (yy + zz);
  final m12 = xy - wz;
  final m13 = xz + wy;
  final m22 = 1.0 - (xx + zz);
  final m23 = yz - wx;
  final m32 = yz + wx;
  final m33 = 1.0 - (xx + yy);

  final ey = math.asin(m13.clamp(-1.0, 1.0));
  double ex, ez;
  if (m13.abs() < 0.9999999) {
    ex = math.atan2(-m23, m33);
    ez = math.atan2(-m12, m11);
  } else {
    ex = math.atan2(m32, m22);
    ez = 0.0;
  }
  return [ex, ey, ez];
}

Map<String, dynamic> parseGlbJson(File file) {
  final bytes = file.readAsBytesSync();
  if (bytes.length < 20) {
    throw Exception('Invalid GLB file (too short: ${bytes.length} bytes)');
  }

  final magic = bytes.buffer.asByteData().getUint32(0, Endian.little);
  if (magic != 0x46546C67) {
    throw Exception('Not a valid binary glTF (.glb) file');
  }

  final jsonLength = bytes.buffer.asByteData().getUint32(12, Endian.little);
  if (20 + jsonLength > bytes.length) {
    throw Exception('Corrupted GLB header (JSON chunk exceeds file length)');
  }
  final jsonBytes = bytes.sublist(20, 20 + jsonLength);
  return jsonDecode(utf8.decode(jsonBytes)) as Map<String, dynamic>;
}

const List<String> requiredHumanoidBones = [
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

const List<String> optionalHumanoidBones = [
  'Spine1',
  'LeftToeBase',
  'RightToeBase',
];

Map<String, dynamic> checkGlbRig(File file) {
  final errors = <String>[];
  final warnings = <String>[];

  late final Map<String, dynamic> gltfJson;
  try {
    gltfJson = parseGlbJson(file);
  } catch (e) {
    return {
      'accepted': false,
      'file': file.path,
      'errors': [e.toString()],
      'warnings': warnings,
      'requiredMapped': 0,
      'requiredTotal': requiredHumanoidBones.length,
      'missingRequiredBones': List<String>.from(requiredHumanoidBones),
    };
  }

  final nodes = (gltfJson['nodes'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  final skins = (gltfJson['skins'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
  final meshes = (gltfJson['meshes'] as List<dynamic>? ?? []);

  if (nodes.isEmpty) {
    errors.add('GLB contains no scene nodes.');
  }
  if (meshes.isEmpty) {
    errors.add('GLB contains no 3D meshes.');
  }
  if (skins.isEmpty) {
    errors.add('GLB has no skeletal skin ("skins" is empty). Export with armature/skinning enabled.');
  }

  int totalJoints = 0;
  for (final s in skins) {
    totalJoints += (s['joints'] as List<dynamic>? ?? []).length;
  }
  if (skins.isNotEmpty && totalJoints == 0) {
    errors.add('GLB skin defines 0 bone joints.');
  }

  final profile = analyzeGlbRig(file, gltfJson: gltfJson);
  final meta = profile['metadata'] as Map<String, dynamic>;
  final mapped = (profile['boneNameMapping'] as Map<String, dynamic>).cast<String, String>();

  final missingRequired = requiredHumanoidBones.where((b) => !mapped.containsKey(b)).toList();
  final missingOptional = optionalHumanoidBones.where((b) => !mapped.containsKey(b)).toList();

  if (missingRequired.isNotEmpty) {
    errors.add('Missing ${missingRequired.length} required humanoid bones: ${missingRequired.join(', ')}');
  }
  if (missingOptional.contains('LeftToeBase') || missingOptional.contains('RightToeBase')) {
    warnings.add('Toe bones missing (${missingOptional.join(', ')}); forward direction auto-detection may default to +Z.');
  }

  // Check optional 10 finger groups
  final nodeNamesLower = nodes.map((n) => (n['name'] as String? ?? '').toLowerCase()).toSet();
  int fingerGroupsMapped = 0;
  for (final side in ['left', 'right']) {
    for (final finger in ['thumb', 'index', 'middle', 'ring', 'pinky']) {
      final canonical = '${side}hand${finger}1';
      final shortCanonical = '${side}hand$finger';
      final found = nodeNamesLower.any(
        (n) => n == canonical || n.endsWith(':$canonical') || n == shortCanonical || n.endsWith(':$shortCanonical'),
      );
      if (found) fingerGroupsMapped++;
    }
  }
  if (fingerGroupsMapped == 0) {
    warnings.add('No finger bones detected; HandPose curl animations will have no effect.');
  } else if (fingerGroupsMapped < 10) {
    warnings.add('Partial finger rig detected ($fingerGroupsMapped/10 finger groups).');
  }

  // Check companion <model>_rig.json if present
  final rigJsonPath = file.path.replaceAll(RegExp(r'\.glb$', caseSensitive: false), '_rig.json');
  final rigJsonFile = File(rigJsonPath);
  bool hasCompanionProfile = rigJsonFile.existsSync();
  bool? companionProfileValid;
  if (hasCompanionProfile) {
    try {
      final raw = jsonDecode(rigJsonFile.readAsStringSync()) as Map<String, dynamic>;
      final boneMap = (raw['boneNameMapping'] as Map<String, dynamic>?) ?? {};
      final kinematics = raw['kinematics'] as Map<String, dynamic>?;
      if (boneMap.isEmpty || kinematics == null) {
        companionProfileValid = false;
        errors.add('Companion rig profile ($rigJsonPath) is missing "boneNameMapping" or "kinematics".');
      } else {
        final nodeNames = nodes.map((n) => n['name'] as String? ?? '').toSet();
        final stale = boneMap.values.where((v) => !nodeNames.contains(v.toString())).toList();
        if (stale.isNotEmpty) {
          companionProfileValid = false;
          errors.add('Companion rig profile references bones not found in GLB: ${stale.join(', ')}');
        } else {
          companionProfileValid = true;
        }
      }
    } catch (e) {
      companionProfileValid = false;
      errors.add('Companion rig profile ($rigJsonPath) is invalid JSON: $e');
    }
  } else {
    warnings.add('No companion _rig.json found ($rigJsonPath). Run "dart run predd3d rig ${file.path}" to generate one.');
  }

  final accepted = errors.isEmpty;
  return {
    'accepted': accepted,
    'file': file.path,
    'rigType': meta['detectedRigType'],
    'skinCount': skins.length,
    'jointCount': totalJoints,
    'requiredMapped': requiredHumanoidBones.length - missingRequired.length,
    'requiredTotal': requiredHumanoidBones.length,
    'missingRequiredBones': missingRequired,
    'missingOptionalBones': missingOptional,
    'fingerGroupsMapped': fingerGroupsMapped,
    'fingerGroupsTotal': 10,
    'companionProfilePath': hasCompanionProfile ? rigJsonPath : null,
    'companionProfileValid': companionProfileValid,
    'errors': errors,
    'warnings': warnings,
    'profile': profile,
  };
}

Map<String, dynamic> analyzeGlbRig(File file, {Map<String, dynamic>? gltfJson}) {
  final parsed = gltfJson ?? parseGlbJson(file);

  final nodes = (parsed['nodes'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();

  // Build parent mapping
  final parentMap = <int, int>{};
  for (int i = 0; i < nodes.length; i++) {
    final children = nodes[i]['children'] as List<dynamic>?;
    if (children != null) {
      for (final c in children) {
        parentMap[c as int] = i;
      }
    }
  }

  // Mutable Euler XYZ per node so we can probe joint axes accurately
  final nodeTranslations = <Vec3>[];
  final nodeEulers = <List<double>>[];
  final nodeScales = <Vec3>[];
  for (final n in nodes) {
    final t = n['translation'] as List<dynamic>?;
    final r = n['rotation'] as List<dynamic>?;
    final s = n['scale'] as List<dynamic>?;
    nodeTranslations.add(
      t != null
          ? Vec3((t[0] as num).toDouble(), (t[1] as num).toDouble(), (t[2] as num).toDouble())
          : Vec3.zero,
    );
    final q = r != null
        ? [
            (r[0] as num).toDouble(),
            (r[1] as num).toDouble(),
            (r[2] as num).toDouble(),
            (r[3] as num).toDouble(),
          ]
        : [0.0, 0.0, 0.0, 1.0];
    nodeEulers.add(_quatToEulerXYZ(q));
    nodeScales.add(
      s != null
          ? Vec3((s[0] as num).toDouble(), (s[1] as num).toDouble(), (s[2] as num).toDouble())
          : const Vec3(1, 1, 1),
    );
  }

  double rootRotY = 0.0;

  Vec3 getWorldPos(int targetIdx) {
    int? cur = targetIdx;
    final chain = <int>[];
    while (cur != null) {
      chain.insert(0, cur);
      cur = parentMap[cur];
    }
    final m = Mat4();
    if (rootRotY != 0.0) {
      final rootMat = Mat4()..setFromTRS(Vec3.zero, [0.0, rootRotY, 0.0], const Vec3(1, 1, 1));
      m.multiply(rootMat);
    }
    for (final c in chain) {
      final local = Mat4()..setFromTRS(nodeTranslations[c], nodeEulers[c], nodeScales[c]);
      m.multiply(local);
    }
    return m.getTranslation();
  }

  final boneAliases = {
    'Hips': ['Hips', 'mixamorig:Hips', 'pelvis', 'Pelvis', 'hip', 'root'],
    'Spine': ['Spine', 'mixamorig:Spine', 'spine_01', 'spine'],
    'Spine1': ['Spine1', 'mixamorig:Spine1', 'spine_02', 'chest'],
    'Neck': ['Neck', 'mixamorig:Neck', 'neck_01', 'neck'],
    'Head': ['Head', 'mixamorig:Head', 'head'],
    'LeftArm': ['LeftArm', 'mixamorig:LeftArm', 'upperarm_l', 'upper_arm.L', 'arm_l'],
    'LeftForeArm': ['LeftForeArm', 'mixamorig:LeftForeArm', 'lowerarm_l', 'forearm.L', 'forearm_l'],
    'LeftHand': ['LeftHand', 'mixamorig:LeftHand', 'hand_l', 'hand.L'],
    'RightArm': ['RightArm', 'mixamorig:RightArm', 'upperarm_r', 'upper_arm.R', 'arm_r'],
    'RightForeArm': ['RightForeArm', 'mixamorig:RightForeArm', 'lowerarm_r', 'forearm.R', 'forearm_r'],
    'RightHand': ['RightHand', 'mixamorig:RightHand', 'hand_r', 'hand.R'],
    'LeftUpLeg': ['LeftUpLeg', 'mixamorig:LeftUpLeg', 'thigh_l', 'thigh.L', 'upperleg_l'],
    'LeftLeg': ['LeftLeg', 'mixamorig:LeftLeg', 'calf_l', 'shin.L', 'lowerleg_l'],
    'LeftFoot': ['LeftFoot', 'mixamorig:LeftFoot', 'foot_l', 'foot.L'],
    'LeftToeBase': ['LeftToeBase', 'mixamorig:LeftToeBase', 'toe_l', 'toe.L', 'LeftToe_End'],
    'RightUpLeg': ['RightUpLeg', 'mixamorig:RightUpLeg', 'thigh_r', 'thigh.R', 'upperleg_r'],
    'RightLeg': ['RightLeg', 'mixamorig:RightLeg', 'calf_r', 'shin.R', 'lowerleg_r'],
    'RightFoot': ['RightFoot', 'mixamorig:RightFoot', 'foot_r', 'foot.R'],
    'RightToeBase': ['RightToeBase', 'mixamorig:RightToeBase', 'toe_r', 'toe.R', 'RightToe_End'],
  };

  int? findNodeIndex(String canonical) {
    final aliases = boneAliases[canonical] ?? [canonical];
    for (final a in aliases) {
      final idx = nodes.indexWhere((n) => (n['name'] as String? ?? '').toLowerCase() == a.toLowerCase());
      if (idx != -1) return idx;
    }
    for (int i = 0; i < nodes.length; i++) {
      final name = (nodes[i]['name'] as String? ?? '').toLowerCase();
      if (name.endsWith(':${canonical.toLowerCase()}') || name.endsWith('_${canonical.toLowerCase()}')) {
        return i;
      }
    }
    return null;
  }

  final matchedBones = <String, String>{};
  for (final entry in boneAliases.entries) {
    final idx = findNodeIndex(entry.key);
    if (idx != null) {
      matchedBones[entry.key] = nodes[idx]['name'] as String;
    }
  }

  // Detect model forward heading and orient root facing +Z before probing axes
  final lFootIdx = findNodeIndex('LeftFoot');
  final lToeIdx = findNodeIndex('LeftToeBase');
  String forwardDirection = '+Z';
  if (lFootIdx != null && lToeIdx != null) {
    final fPos = getWorldPos(lFootIdx);
    final tPos = getWorldPos(lToeIdx);
    if (tPos.z < fPos.z) {
      forwardDirection = '-Z';
      rootRotY = math.pi;
    }
  }

  const delta = 0.15;
  Vec3 probeAxis(int boneIdx, int downstreamIdx, int axisIdx) {
    final before = getWorldPos(downstreamIdx);
    nodeEulers[boneIdx][axisIdx] += delta;
    final after = getWorldPos(downstreamIdx);
    nodeEulers[boneIdx][axisIdx] -= delta;
    return after - before;
  }

  Map<String, dynamic> probeBestAxis(int boneIdx, int downstreamIdx, Vec3 targetDir) {
    const names = ['x', 'y', 'z'];
    var bestAx = 'x';
    var bestSign = 1;
    var bestDot = -1.0;
    for (int ax = 0; ax < 3; ax++) {
      final d = probeAxis(boneIdx, downstreamIdx, ax);
      final dot = d.dot(targetDir);
      if (dot.abs() > bestDot) {
        bestDot = dot.abs();
        bestAx = names[ax];
        bestSign = dot >= 0 ? 1 : -1;
      }
    }
    return {'axis': bestAx, 'sign': bestSign};
  }

  Map<String, dynamic> probeArm(int? armIdx, int? foreArmIdx, int? handIdx) {
    if (armIdx == null || (foreArmIdx == null && handIdx == null)) {
      return {
        'abductionAxis': 'x',
        'abductionSign': -1,
        'flexionAxis': 'z',
        'flexionSign': 1,
        'restElevationDeg': 45.0,
        'targetNeutralHangDeg': 10.0,
      };
    }
    final endIdx = handIdx ?? foreArmIdx!;
    final upperEndIdx = foreArmIdx ?? endIdx;
    final aPos = getWorldPos(armIdx);
    final uPos = getWorldPos(upperEndIdx);
    final dir = uPos - aPos;
    final restDeg = math.atan2(dir.x.abs(), math.max(-dir.y, 0.001)) * 180.0 / math.pi;

    const names = ['x', 'y', 'z'];
    final deltas = [
      probeAxis(armIdx, endIdx, 0),
      probeAxis(armIdx, endIdx, 1),
      probeAxis(armIdx, endIdx, 2),
    ];

    int flexIdx = 0;
    double maxDz = -1.0;
    for (int i = 0; i < 3; i++) {
      if (deltas[i].z.abs() > maxDz) {
        maxDz = deltas[i].z.abs();
        flexIdx = i;
      }
    }
    final flexSign = deltas[flexIdx].z >= 0 ? 1 : -1;

    int abdIdx = 2;
    double maxFrontal = -1.0;
    for (int i = 0; i < 3; i++) {
      if (i == flexIdx) continue;
      final f = math.sqrt(deltas[i].x * deltas[i].x + deltas[i].y * deltas[i].y);
      if (f > maxFrontal) {
        maxFrontal = f;
        abdIdx = i;
      }
    }
    final abdSign = deltas[abdIdx].y >= 0 ? 1 : -1;

    return {
      'abductionAxis': names[abdIdx],
      'abductionSign': abdSign,
      'flexionAxis': names[flexIdx],
      'flexionSign': flexSign,
      'restElevationDeg': double.parse(restDeg.toStringAsFixed(1)),
      'targetNeutralHangDeg': 10.0,
    };
  }

  final lArmIdx = findNodeIndex('LeftArm');
  final lForeIdx = findNodeIndex('LeftForeArm');
  final lHandIdx = findNodeIndex('LeftHand');
  final rArmIdx = findNodeIndex('RightArm');
  final rForeIdx = findNodeIndex('RightForeArm');
  final rHandIdx = findNodeIndex('RightHand');

  final leftArmCal = probeArm(lArmIdx, lForeIdx, lHandIdx);
  final rightArmCal = probeArm(rArmIdx, rForeIdx, rHandIdx);

  // Drop arms to neutral hang before probing elbow flexion (+Z forward)
  Map<String, dynamic> probeElbow(int? armIdx, Map<String, dynamic> armCal, int? foreIdx, int? handIdx) {
    if (foreIdx == null || handIdx == null) return {'axis': 'x', 'sign': 1};
    const names = ['x', 'y', 'z'];
    int? abdIdx;
    double savedAbd = 0.0;
    if (armIdx != null) {
      abdIdx = names.indexOf(armCal['abductionAxis'] as String);
      savedAbd = nodeEulers[armIdx][abdIdx];
      final restDeg = armCal['restElevationDeg'] as double;
      final targetDeg = armCal['targetNeutralHangDeg'] as double;
      final hangRad = math.max(0.0, restDeg - targetDeg) * math.pi / 180.0;
      nodeEulers[armIdx][abdIdx] -= (armCal['abductionSign'] as int) * hangRad;
    }
    final res = probeBestAxis(foreIdx, handIdx, const Vec3(0, 0, 1));
    if (armIdx != null && abdIdx != null) {
      nodeEulers[armIdx][abdIdx] = savedAbd;
    }
    return res;
  }

  final leftElbowCal = probeElbow(lArmIdx, leftArmCal, lForeIdx, lHandIdx);
  final rightElbowCal = probeElbow(rArmIdx, rightArmCal, rForeIdx, rHandIdx);

  final lUpLegIdx = findNodeIndex('LeftUpLeg');
  final lLegIdx = findNodeIndex('LeftLeg');
  final rUpLegIdx = findNodeIndex('RightUpLeg');
  final rLegIdx = findNodeIndex('RightLeg');
  final rFootIdx = findNodeIndex('RightFoot');
  final rToeIdx = findNodeIndex('RightToeBase');

  Map<String, dynamic> probeHip(int? upLegIdx, int? legIdx, double abdDirX) {
    if (upLegIdx == null || legIdx == null) {
      return {'flexionAxis': 'x', 'flexionSign': 1, 'abductionAxis': 'z', 'abductionSign': abdDirX >= 0 ? 1 : -1};
    }
    final f = probeBestAxis(upLegIdx, legIdx, const Vec3(0, 0, 1));
    final a = probeBestAxis(upLegIdx, legIdx, Vec3(abdDirX, 0, 0));
    return {
      'flexionAxis': f['axis'],
      'flexionSign': f['sign'],
      'abductionAxis': a['axis'],
      'abductionSign': a['sign'],
    };
  }

  final leftHipCal = probeHip(lUpLegIdx, lLegIdx, 1.0);
  final rightHipCal = probeHip(rUpLegIdx, rLegIdx, -1.0);

  final leftKneeCal = (lLegIdx != null && lFootIdx != null)
      ? probeBestAxis(lLegIdx, lFootIdx, const Vec3(0, 0, -1))
      : {'axis': 'x', 'sign': -1};
  final rightKneeCal = (rLegIdx != null && rFootIdx != null)
      ? probeBestAxis(rLegIdx, rFootIdx, const Vec3(0, 0, -1))
      : {'axis': 'x', 'sign': -1};

  final leftAnkleCal = (lFootIdx != null && lToeIdx != null)
      ? probeBestAxis(lFootIdx, lToeIdx, const Vec3(0, 1, 0))
      : {'axis': 'x', 'sign': 1};
  final rightAnkleCal = (rFootIdx != null && rToeIdx != null)
      ? probeBestAxis(rFootIdx, rToeIdx, const Vec3(0, 1, 0))
      : {'axis': 'x', 'sign': 1};

  String detectedType = 'Standard';
  final sampleNames = matchedBones.values.toList();
  if (sampleNames.any((n) => n.startsWith('mixamorig:'))) {
    detectedType = 'Mixamo';
  } else if (sampleNames.any((n) => n.contains('Wolf3D') || n == 'Hips')) {
    detectedType = 'ReadyPlayerMe';
  } else if (sampleNames.any((n) => n.contains('.L') || n.contains('.R'))) {
    detectedType = 'Blender Rigify';
  } else if (sampleNames.any((n) => n.contains('_l') || n.contains('pelvis'))) {
    detectedType = 'Unreal Engine';
  }

  return <String, dynamic>{
    'metadata': {
      'generatedBy': 'predd3d Rig Profile Generator',
      'detectedRigType': detectedType,
      'mappedBonesCount': matchedBones.length,
      'instructions': 'Edit this file to tweak joint behavior. You can also paste this file into AI to fix inverted limbs or customize rotations.',
    },
    'modelOrientation': {
      'exportedForwardDirection': forwardDirection,
      'rotationYOffsetDeg': forwardDirection == '-Z' ? 180.0 : 0.0,
    },
    'boneNameMapping': matchedBones,
    'kinematics': {
      'leftArm': leftArmCal,
      'rightArm': rightArmCal,
      'leftElbow': leftElbowCal,
      'rightElbow': rightElbowCal,
      'leftHip': leftHipCal,
      'rightHip': rightHipCal,
      'leftKnee': leftKneeCal,
      'rightKnee': rightKneeCal,
      'leftAnkle': leftAnkleCal,
      'rightAnkle': rightAnkleCal,
    },
  };
}
