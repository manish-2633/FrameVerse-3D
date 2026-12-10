import 'package:flutter/material.dart';
import 'package:thermion_flutter/thermion_flutter.dart';
import 'package:vector_math/vector_math_64.dart' as v;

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
      home: const MilestoneOneViewer(),
    );
  }
}

class MilestoneOneViewer extends StatefulWidget {
  const MilestoneOneViewer({super.key});

  @override
  State<MilestoneOneViewer> createState() => _MilestoneOneViewerState();
}

class _MilestoneOneViewerState extends State<MilestoneOneViewer> {
  bool _isOrbitMode = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FrameVerse 3D — M1'),
        actions: [
          IconButton(
            tooltip: _isOrbitMode ? 'Lock Flat View' : 'Enable 3D Orbit',
            icon: Icon(
              _isOrbitMode ? Icons.threed_rotation : Icons.crop_portrait,
            ),
            onPressed: () => setState(() => _isOrbitMode = !_isOrbitMode),
          ),
        ],
      ),
      body: ViewerWidget(
        assetPath: 'assets/models/test_model.glb',
        transformToUnitCube: true,
        initialCameraPosition: v.Vector3(0, 0, 4.5),
        directLight: DirectLight.sun(direction: v.Vector3(0.3, -0.8, -1.0)),
        manipulatorType: _isOrbitMode
            ? ManipulatorType.ORBIT
            : ManipulatorType.NONE,
      ),
    );
  }
}
