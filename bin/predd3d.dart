import 'dart:io';
import 'generate_rig_profile.dart' as rig_gen;

void main(List<String> args) {
  if (args.isEmpty || args.contains('-h') || args.contains('--help') || args.contains('help')) {
    printHelp();
    exit(0);
  }

  final firstArg = args[0];

  // Subcommand: rig <path> [output]
  if (firstArg == 'rig' || firstArg == 'generate') {
    if (args.length < 2) {
      stderr.writeln('Error: Missing model path. Usage: predd3d rig <path/to/model.glb>');
      exit(1);
    }
    rig_gen.main(args.sublist(1));
    return;
  }

  // Subcommand: inspect <path>
  if (firstArg == 'inspect') {
    if (args.length < 2) {
      stderr.writeln('Error: Missing model path. Usage: predd3d inspect <path/to/model.glb>');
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
  🦴 predd3d CLI — 3D Humanoid Kinematics & Rig Profile Tool
======================================================================

Usage:
  predd3d <path/to/model.glb>             Generate rig profile for a 3D model
  predd3d rig <path/to/model.glb>         Generate rig profile (<model>_rig.json)
  predd3d inspect <path/to/model.glb>     Inspect rig bones & rest pose without saving
  predd3d --version                       Show version

Examples:
  predd3d assets/models/character.glb
  predd3d rig assets/models/character.glb assets/models/custom_rig.json
  predd3d inspect assets/models/character.glb
''');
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
    stdout.writeln('Left Arm:         Abduction: local ${kinematics['leftArm']['abductionAxis'].toUpperCase()} (sign: ${kinematics['leftArm']['abductionSign']}), Flexion: local ${kinematics['leftArm']['flexionAxis'].toUpperCase()}');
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
