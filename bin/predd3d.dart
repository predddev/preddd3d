import 'dart:convert';
import 'dart:io';
import 'generate_rig_profile.dart' as rig_gen;

void main(List<String> args) {
  if (args.isEmpty ||
      args.contains('-h') ||
      args.contains('--help') ||
      args.first == 'help') {
    printHelp();
    exit(0);
  }

  final firstArg = args[0];

  // Subcommand: check / validate <path> [--json]
  if (firstArg == 'check' || firstArg == 'validate') {
    if (args.length < 2) {
      stderr.writeln('Error: Missing model path. Usage: dart run predd3d check <path/to/model.glb> [--json]');
      exit(1);
    }
    final jsonMode = args.contains('--json');
    final modelPath = args.skip(1).firstWhere((a) => !a.startsWith('-'), orElse: () => '');
    if (modelPath.isEmpty) {
      stderr.writeln('Error: Missing model path. Usage: dart run predd3d check <path/to/model.glb> [--json]');
      exit(1);
    }
    final ok = checkModel(modelPath, jsonOutput: jsonMode);
    exit(ok ? 0 : 1);
  }

  // Subcommand: doctor
  if (firstArg == 'doctor') {
    final ok = runDoctor();
    exit(ok ? 0 : 1);
  }

  // Subcommand: rig <path> [output]
  if (firstArg == 'rig' || firstArg == 'generate') {
    if (args.length < 2) {
      stderr.writeln('Error: Missing model path. Usage: dart run predd3d rig <path/to/model.glb>');
      exit(1);
    }
    rig_gen.main(args.sublist(1));
    return;
  }

  // Subcommand: inspect <path>
  if (firstArg == 'inspect') {
    if (args.length < 2) {
      stderr.writeln('Error: Missing model path. Usage: dart run predd3d inspect <path/to/model.glb>');
      exit(1);
    }
    inspectModel(args[1]);
    return;
  }

  // Subcommand: version / -v
  if (firstArg == 'version' || firstArg == '-v' || firstArg == '--version') {
    stdout.writeln('predd3d CLI version 0.1.0');
    return;
  }

  // Default behavior if given a .glb file directly: predd3d <path/to/model.glb>
  if (firstArg.toLowerCase().endsWith('.glb')) {
    rig_gen.main(args);
    return;
  }

  stderr.writeln('Unknown command or file: "$firstArg"');
  printHelp();
  exit(1);
}

void printHelp() {
  stdout.writeln('''
======================================================================
  🦴 predd3d CLI — 3D Humanoid Rig Validation & Setup Tool
======================================================================

Usage:
  dart run predd3d check <path/to/model.glb> [--json]   Verify if a GLB rig is accepted
  dart run predd3d rig <path/to/model.glb> [out.json]   Generate rig profile (<model>_rig.json)
  dart run predd3d inspect <path/to/model.glb>          Inspect rig bones & rest pose axes
  dart run predd3d doctor                               Verify project setup, assets & all GLBs
  dart run predd3d <path/to/model.glb>                  Shorthand for "rig"
  dart run predd3d --version                            Show CLI version

Examples:
  dart run predd3d check assets/models/character.glb
  dart run predd3d check assets/models/character.glb --json
  dart run predd3d rig assets/models/character.glb
  dart run predd3d inspect assets/models/character.glb
  dart run predd3d doctor

Global install (optional):
  dart pub global activate predd3d
  predd3d check assets/models/character.glb
''');
}

bool checkModel(String glbPath, {bool jsonOutput = false}) {
  final file = File(glbPath);
  if (!file.existsSync()) {
    if (jsonOutput) {
      stdout.writeln(const JsonEncoder.withIndent('  ').convert({
        'accepted': false,
        'file': glbPath,
        'errors': ['File not found at "$glbPath"'],
      }));
    } else {
      stderr.writeln('❌ RIG REJECTED — File not found at "$glbPath"');
    }
    return false;
  }

  final report = rig_gen.checkGlbRig(file);
  final accepted = report['accepted'] as bool;

  if (jsonOutput) {
    final summary = Map<String, dynamic>.from(report)..remove('profile');
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(summary));
    return accepted;
  }

  stdout.writeln('======================================================================');
  stdout.writeln(' Checking 3D Rig: $glbPath');
  stdout.writeln('======================================================================');

  final rigType = report['rigType'] ?? 'Unknown';
  final reqMapped = report['requiredMapped'] ?? 0;
  final reqTotal = report['requiredTotal'] ?? 16;
  final skinCount = report['skinCount'] ?? 0;
  final jointCount = report['jointCount'] ?? 0;
  final fingersMapped = report['fingerGroupsMapped'] ?? 0;
  final fingersTotal = report['fingerGroupsTotal'] ?? 10;
  final companionPath = report['companionProfilePath'];
  final companionValid = report['companionProfileValid'];
  final errors = (report['errors'] as List<dynamic>? ?? []).cast<String>();
  final warnings = (report['warnings'] as List<dynamic>? ?? []).cast<String>();

  stdout.writeln('Rig Architecture : $rigType');
  stdout.writeln('Skins / Joints   : $skinCount skin(s), $jointCount joint(s)');
  stdout.writeln('Required Bones   : $reqMapped / $reqTotal');
  stdout.writeln('Finger Groups    : $fingersMapped / $fingersTotal');
  if (companionPath != null) {
    stdout.writeln('Rig Profile JSON : $companionPath (${companionValid == true ? "valid" : "invalid"})');
  } else {
    stdout.writeln('Rig Profile JSON : Not found (runtime auto-calibration will be used)');
  }

  if (warnings.isNotEmpty) {
    stdout.writeln('\n⚠️  Warnings:');
    for (final w in warnings) {
      stdout.writeln('   • $w');
    }
  }

  if (errors.isNotEmpty) {
    stdout.writeln('\n❌ Errors:');
    for (final e in errors) {
      stdout.writeln('   • $e');
    }
  }

  stdout.writeln('');
  if (accepted) {
    stdout.writeln('✅ RIG ACCEPTED — Model is ready for predd3d.');
  } else {
    stdout.writeln('❌ RIG REJECTED — Fix the errors above before using this model.');
  }
  return accepted;
}

bool runDoctor() {
  stdout.writeln('======================================================================');
  stdout.writeln(' 🩺 predd3d Doctor — Project & Asset Setup Check');
  stdout.writeln('======================================================================');

  bool allHealthy = true;

  // 1. pubspec.yaml check
  final pubspec = File('pubspec.yaml');
  if (!pubspec.existsSync()) {
    stdout.writeln('❌ pubspec.yaml not found in current directory (${Directory.current.path}).');
    stdout.writeln('   Run this command from the root of your Flutter project.');
    return false;
  }

  final pubContent = pubspec.readAsStringSync();
  final isPackageItself = RegExp(r'^name:\s*predd3d\b', multiLine: true).hasMatch(pubContent);
  final hasDep = isPackageItself || RegExp(r'^\s*predd3d\s*:', multiLine: true).hasMatch(pubContent);
  if (hasDep) {
    stdout.writeln(isPackageItself
        ? '✅ Running inside predd3d package repository'
        : '✅ predd3d dependency found in pubspec.yaml');
  } else {
    stdout.writeln('❌ predd3d dependency missing in pubspec.yaml. Run: flutter pub add predd3d');
    allHealthy = false;
  }

  // 2. Scan for .glb models in standard asset folders
  final candidateDirs = ['assets/models', 'example/assets/models', 'assets'];
  final glbFiles = <File>[];
  final seenPaths = <String>{};
  for (final dirPath in candidateDirs) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) continue;
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is File && entity.path.toLowerCase().endsWith('.glb')) {
        if (seenPaths.add(entity.path)) {
          glbFiles.add(entity);
        }
      }
    }
  }

  if (glbFiles.isEmpty) {
    stdout.writeln('ℹ️  No .glb models found in assets/models/ (OK if using procedural HumanModel only).');
  } else {
    stdout.writeln('\n📦 Found ${glbFiles.length} GLB model(s):');
    for (final glb in glbFiles) {
      final report = rig_gen.checkGlbRig(glb);
      final ok = report['accepted'] as bool;
      final reqMapped = report['requiredMapped'];
      final reqTotal = report['requiredTotal'];
      final rigType = report['rigType'];
      final hasProfile = report['companionProfilePath'] != null;
      if (ok) {
        stdout.writeln(
          '   ✅ ${glb.path} — ACCEPTED ($rigType, $reqMapped/$reqTotal bones'
          '${hasProfile ? ", rig JSON present" : ", no _rig.json yet"})',
        );
      } else {
        allHealthy = false;
        final errors = (report['errors'] as List<dynamic>).join('; ');
        stdout.writeln('   ❌ ${glb.path} — REJECTED ($errors)');
      }
    }
  }

  // 3. Check asset declaration in pubspec.yaml (or example/pubspec.yaml)
  final assetPubspec = isPackageItself ? File('example/pubspec.yaml') : pubspec;
  if (assetPubspec.existsSync()) {
    final assetText = assetPubspec.readAsStringSync();
    if (glbFiles.isNotEmpty && !assetText.contains('assets/models')) {
      stdout.writeln('\n⚠️  ${assetPubspec.path} does not list "assets/models/" under flutter: assets:.');
    } else if (glbFiles.isNotEmpty) {
      stdout.writeln('\n✅ Asset folder declared in ${assetPubspec.path}');
    }
  }

  // 4. Web 3D engine assets check (only needed inside predd3d package repo; consumer apps get them via package assets)
  if (isPackageItself) {
    final jsDir = Directory('assets/js');
    const requiredScripts = [
      'three.min.js',
      'GLTFLoader.js',
      'OrbitControls.js',
      'human_3d_renderer.js',
    ];
    final missingScripts = requiredScripts
        .where((s) => !File('${jsDir.path}/$s').existsSync())
        .toList();
    if (missingScripts.isEmpty) {
      stdout.writeln('✅ All bundled WebGL 3D engine scripts present in assets/js/');
    } else {
      allHealthy = false;
      stdout.writeln('❌ Missing WebGL 3D engine scripts in assets/js/: ${missingScripts.join(', ')}');
    }
  }

  stdout.writeln('');
  stdout.writeln(allHealthy
      ? '✅ Doctor check passed — everything looks ready.'
      : '⚠️  Doctor found issues above to resolve.');
  return allHealthy;
}

void inspectModel(String glbPath) {
  final file = File(glbPath);
  if (!file.existsSync()) {
    stderr.writeln('Error: File not found at "$glbPath"');
    exit(1);
  }

  stdout.writeln('🔍 Inspecting: $glbPath...');
  try {
    final profile = rig_gen.analyzeGlbRig(file);
    final meta = profile['metadata'] as Map<String, dynamic>;
    final orientation = profile['modelOrientation'] as Map<String, dynamic>;
    final kinematics = profile['kinematics'] as Map<String, dynamic>;
    final bones = profile['boneNameMapping'] as Map<String, dynamic>;

    stdout.writeln('\n--- Rig Summary ---');
    stdout.writeln('Rig Architecture: ${meta['detectedRigType']}');
    stdout.writeln('Bones Mapped:     ${meta['mappedBonesCount']} / 19');
    stdout.writeln('Facing Direction: ${orientation['exportedForwardDirection']} (Y-offset: ${orientation['rotationYOffsetDeg']}°)');

    stdout.writeln('\n--- Arm Rest Angles ---');
    stdout.writeln('Left Arm Rest:    ${kinematics['leftArm']['restElevationDeg']}° (Elevation from vertical)');
    stdout.writeln('Right Arm Rest:   ${kinematics['rightArm']['restElevationDeg']}°');

    stdout.writeln('\n--- Key Kinematic Axes ---');
    stdout.writeln('Left Arm:         Abduction: local ${kinematics['leftArm']['abductionAxis'].toUpperCase()} (sign: ${kinematics['leftArm']['abductionSign']}), Flexion: local ${kinematics['leftArm']['flexionAxis'].toUpperCase()} (sign: ${kinematics['leftArm']['flexionSign']})');
    stdout.writeln('Left Hip:         Flexion: local ${kinematics['leftHip']['flexionAxis'].toUpperCase()} (sign: ${kinematics['leftHip']['flexionSign']}), Abduction: local ${kinematics['leftHip']['abductionAxis'].toUpperCase()} (sign: ${kinematics['leftHip']['abductionSign']})');
    stdout.writeln('Left Knee:        Axis: local ${kinematics['leftKnee']['axis'].toUpperCase()} (sign: ${kinematics['leftKnee']['sign']})');
    stdout.writeln('Left Elbow:       Axis: local ${kinematics['leftElbow']['axis'].toUpperCase()} (sign: ${kinematics['leftElbow']['sign']})');

    stdout.writeln('\n--- Mapped Bones ---');
    bones.forEach((k, v) => stdout.writeln('  $k -> $v'));
    stdout.writeln('\n✅ Model inspection complete.');
  } catch (e) {
    stderr.writeln('Failed to inspect model: $e');
    exit(1);
  }
}
