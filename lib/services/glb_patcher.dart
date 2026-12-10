import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

class GlbPatcher {
  /// Patches a template .glb in memory with a new frame color and/or screenshot texture.
  static Uint8List patch({
    required Uint8List templateBytes,
    Color? frameColor,
    double metallic = 0.85,
    double roughness = 0.25,
    Uint8List? screenshotBytes,
    String screenshotMimeType = 'image/png',
  }) {
    final view = ByteData.sublistView(templateBytes);

    // 1. Parse GLB header (12 bytes) & JSON chunk
    final jsonLength = view.getUint32(12, Endian.little);
    final jsonStart = 20;
    final jsonString = utf8.decode(
      templateBytes.sublist(jsonStart, jsonStart + jsonLength),
    );
    final gltf = jsonDecode(jsonString) as Map<String, dynamic>;

    // 2. Parse BIN chunk
    final binHeaderStart = jsonStart + jsonLength;
    final binLength = view.getUint32(binHeaderStart, Endian.little);
    final binStart = binHeaderStart + 8;
    final binBytes = BytesBuilder(copy: false)
      ..add(templateBytes.sublist(binStart, binStart + binLength));

    // 3. Patch FrameBody color (falls back to materials[0] for test_model.glb)
    final materials = (gltf['materials'] as List?)?.cast>();
    if (frameColor != null && materials != null && materials.isNotEmpty) {
      final frameMat = materials.firstWhere(
        (m) => m['name'] == 'FrameBody',
        orElse: () => materials.first,
      );
      final pbr = (frameMat['pbrMetallicRoughness'] as Map<String, dynamic>?) ??
          <String, dynamic>{};
      pbr['baseColorFactor'] = [
        frameColor.r,
        frameColor.g,
        frameColor.b,
        1.0,
      ];
      pbr['metallicFactor'] = metallic;
      pbr['roughnessFactor'] = roughness;
      frameMat['pbrMetallicRoughness'] = pbr;
    }

    // 4. Patch ScreenMesh texture with the user's screenshot
    if (screenshotBytes != null) {
      // Pad existing BIN data to 4-byte alignment
      while (binBytes.length % 4 != 0) {
        binBytes.addByte(0);
      }
      final newOffset = binBytes.length;
      binBytes.add(screenshotBytes);
      while (binBytes.length % 4 != 0) {
        binBytes.addByte(0);
      }

      final bufferViews = (gltf['bufferViews'] as List).cast>();
      final newBufferViewIndex = bufferViews.length;
      bufferViews.add({
        'buffer': 0,
        'byteOffset': newOffset,
        'byteLength': screenshotBytes.length,
      });

      final buffers = (gltf['buffers'] as List).cast>();
      buffers[0]['byteLength'] = binBytes.length;

      // Find the ScreenMesh image index (or fall back to images[0])
      final images = (gltf['images'] as List?)?.cast>();
      final textures = (gltf['textures'] as List?)?.cast>();
      if (images != null && images.isNotEmpty) {
        int targetImageIndex = 0;

        if (materials != null && textures != null) {
          final screenMat = materials.where((m) => m['name'] == 'ScreenMesh').firstOrNull;
          final texIndex = screenMat?['pbrMetallicRoughness']?['baseColorTexture']?['index'] ??
              screenMat?['emissiveTexture']?['index'];
          if (texIndex is int && texIndex < textures.length) {
            targetImageIndex = (textures[texIndex]['source'] as int?) ?? 0;
          }
        }

        images[targetImageIndex] = {
          'bufferView': newBufferViewIndex,
          'mimeType': screenshotMimeType,
        };
      }
    }

    // 5. Re-encode JSON chunk (padded with spaces 0x20 to 4-byte boundary)
    final newJsonBuilder = BytesBuilder(copy: false)
      ..add(utf8.encode(jsonEncode(gltf)));
    while (newJsonBuilder.length % 4 != 0) {
      newJsonBuilder.addByte(0x20);
    }
    final newJsonBytes = newJsonBuilder.toBytes();
    final newBinBytes = binBytes.toBytes();

    // 6. Reassemble final GLB binary
    final totalLength = 12 + 8 + newJsonBytes.length + 8 + newBinBytes.length;
    final out = Uint8List(totalLength);
    final outView = ByteData.sublistView(out);

    // Header
    outView.setUint32(0, 0x46546C67, Endian.little); // "glTF"
    outView.setUint32(4, 2, Endian.little);          // version 2
    outView.setUint32(8, totalLength, Endian.little);

    // JSON chunk
    outView.setUint32(12, newJsonBytes.length, Endian.little);
    outView.setUint32(16, 0x4E4F534A, Endian.little); // "JSON"
    out.setRange(20, 20 + newJsonBytes.length, newJsonBytes);

    // BIN chunk
    final newBinHeader = 20 + newJsonBytes.length;
    outView.setUint32(newBinHeader, newBinBytes.length, Endian.little);
    outView.setUint32(newBinHeader + 4, 0x004E4942, Endian.little); // "BIN\0"
    out.setRange(newBinHeader + 8, totalLength, newBinBytes);

    return out;
  }
}
