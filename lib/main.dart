import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:thermion_flutter/thermion_flutter.dart';
import 'package:vector_math/vector_math_64.dart' as v;

import 'services/glb_patcher.dart';

void main() {
  runApp(const FrameVerseApp());
}

class FrameVerseApp extends StatelessWidget {
  const FrameVerseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FrameVerse 3D',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const FrameEditorScreen(),
    );
  }
}

class FrameEditorScreen extends StatefulWidget {
  const FrameEditorScreen({super.key});

  @override
  State<FrameEditorScreen> createState() => _FrameEditorScreenState();
}

class _FrameEditorScreenState extends State<FrameEditorScreen> {
  static const List<Color> _swatches = [
    Color(0xFF1C1C1E), // Midnight Black
    Color(0xFF8E8E93), // Natural Titanium
    Color(0xFFF2F2F7), // Frost White
    Color(0xFF1E3A8A), // Cobalt Blue
    Color(0xFFD97706), // Sunset Gold
  ];

  ThermionViewer? _viewer;
  ThermionAsset? _currentAsset;
  Uint8List? _templateGlbBytes;
  Uint8List? _screenshotBytes;
  String _screenshotMime = 'image/png';
  Color _selectedColor = _swatches.first;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initViewer();
  }

  Future<void> _initViewer() async {
    final raw = await rootBundle.load('assets/models/test_model.glb');
    _templateGlbBytes = raw.buffer.asUint8List();

    final viewer = await ThermionFlutterPlugin.createViewer();
    await viewer.addDirectLight(
      DirectLight.sun(direction: v.Vector3(0.3, -0.8, -1.0)),
    );
    final camera = await viewer.getActiveCamera();
    await camera.lookAt(v.Vector3(0, 0, 4.5));

    setState(() => _viewer = viewer);
    await _rebuild3DModel();
  }

  Future<void> _rebuild3DModel() async {
    final viewer = _viewer;
    final template = _templateGlbBytes;
    if (viewer == null || template == null) return;

    setState(() => _isLoading = true);

    final patchedBytes = GlbPatcher.patch(
      templateBytes: template,
      frameColor: _selectedColor,
      screenshotBytes: _screenshotBytes,
      screenshotMimeType: _screenshotMime,
    );

    if (_currentAsset != null) {
      await viewer.destroyAsset(_currentAsset!);
    }
    _currentAsset = await viewer.loadGltfFromBuffer(patchedBytes);
    await _currentAsset?.transformToUnitCube();

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickScreenshot() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final bytes = await File(picked.path).readAsBytes();
    final isJpg = picked.path.toLowerCase().endsWith('.jpg') ||
        picked.path.toLowerCase().endsWith('.jpeg');

    _screenshotBytes = bytes;
    _screenshotMime = isJpg ? 'image/jpeg' : 'image/png';
    await _rebuild3DModel();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FrameVerse 3D — M2'),
        actions: [
          IconButton(
            tooltip: 'Pick Screenshot',
            icon: const Icon(Icons.add_photo_alternate_outlined),
            onPressed: _pickScreenshot,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                if (_viewer != null) ThermionWidget(viewer: _viewer!),
                if (_isLoading)
                  const Center(child: CircularProgressIndicator()),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: _swatches.map((color) {
                      final selected = color == _selectedColor;
                      return GestureDetector(
                        onTap: () {
                          _selectedColor = color;
                          _rebuild3DModel();
                        },
                        child: Container(
                          margin: const EdgeInsets.only(right: 12),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected ? Colors.blueAccent : Colors.white38,
                              width: selected ? 3 : 1,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  FilledButton.icon(
                    onPressed: _pickScreenshot,
                    icon: const Icon(Icons.screenshot),
                    label: const Text('Screenshot'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
