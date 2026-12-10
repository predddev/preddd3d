import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../bin/generate_rig_profile.dart' as rig_gen;

File _createMockGlb(Directory dir, String name, Map<String, dynamic> gltf) {
  final jsonBytes = utf8.encode(jsonEncode(gltf));
  final paddedLen = (jsonBytes.length + 3) & ~3;
  final paddedJson = Uint8List(paddedLen)..setAll(0, jsonBytes);
  for (int i = jsonBytes.length; i < paddedLen; i++) {
    paddedJson[i] = 0x20; // space padding per glTF spec
  }

  final totalLen = 12 + 8 + paddedLen;
  final data = ByteData(totalLen);
  data.setUint32(0, 0x46546C67, Endian.little); // "glTF"
  data.setUint32(4, 2, Endian.little);
  data.setUint32(8, totalLen, Endian.little);
  data.setUint32(12, paddedLen, Endian.little);
  data.setUint32(16, 0x4E4F534A, Endian.little); // "JSON"

  final bytes = Uint8List(totalLen);
  bytes.setAll(0, data.buffer.asUint8List());
  bytes.setAll(20, paddedJson);

  final file = File('${dir.path}/$name');
  file.writeAsBytesSync(bytes);
  return file;
}

void main() {
  group('CLI Rig Validation (checkGlbRig)', () {
    test('accepts bundled ReadyPlayerMe and Mixamo GLBs', () {
      final rpm = rig_gen.checkGlbRig(File('example/assets/models/human_male.glb'));
      expect(rpm['accepted'], isTrue);
      expect(rpm['rigType'], 'ReadyPlayerMe');
      expect(rpm['requiredMapped'], 16);
      expect(rpm['fingerGroupsMapped'], 10);
      expect(rpm['companionProfileValid'], isTrue);

      final mixamo = rig_gen.checkGlbRig(File('example/assets/models/man.glb'));
      expect(mixamo['accepted'], isTrue);
      expect(mixamo['rigType'], 'Mixamo');
      expect(mixamo['requiredMapped'], 16);
      expect(mixamo['fingerGroupsMapped'], 10);
      expect(mixamo['companionProfileValid'], isTrue);
    });

    test('rejects GLB missing skin and required humanoid bones', () {
      final tempDir = Directory.systemTemp.createTempSync('predd3d_test_');
      try {
        final badGlb = _createMockGlb(tempDir, 'cube.glb', {
          'asset': {'version': '2.0'},
          'nodes': [
            {'name': 'Cube', 'mesh': 0},
          ],
          'meshes': [
            {'name': 'CubeMesh'},
          ],
        });

        final res = rig_gen.checkGlbRig(badGlb);
        expect(res['accepted'], isFalse);
        expect(res['requiredMapped'], 0);
        expect((res['missingRequiredBones'] as List).length, 16);
        expect((res['errors'] as List), isNotEmpty);
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });
  });
}
