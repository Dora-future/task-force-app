import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

enum CameraMoodCue { smileDetected, noClearSmile, noFace }

/// Opens only after the user chooses the camera check-in and captures one still.
class CameraCaptureScreen extends StatefulWidget {
  const CameraCaptureScreen({super.key});

  @override
  State<CameraCaptureScreen> createState() => _CameraCaptureScreenState();
}

class _CameraCaptureScreenState extends State<CameraCaptureScreen> {
  CameraController? _controller;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('No camera is available.');
      final camera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  Future<void> _captureAndCheck() async {
    final controller = _controller;
    if (controller == null || _busy) return;
    setState(() => _busy = true);
    String? imagePath;
    FaceDetector? detector;
    try {
      final image = await controller.takePicture();
      imagePath = image.path;
      detector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true,
          performanceMode: FaceDetectorMode.fast,
        ),
      );
      final faces = await detector.processImage(
        InputImage.fromFilePath(image.path),
      );
      if (!mounted) return;
      if (faces.isEmpty) {
        Navigator.of(context).pop(CameraMoodCue.noFace);
        return;
      }
      final smile = faces.first.smilingProbability;
      Navigator.of(context).pop(
        smile != null && smile >= 0.65
            ? CameraMoodCue.smileDetected
            : CameraMoodCue.noClearSmile,
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not analyze the photo: $error');
      }
    } finally {
      await detector?.close();
      if (imagePath != null) {
        try {
          await File(imagePath).delete();
        } on FileSystemException {
          // Temporary capture cleanup is best effort if the platform already removed it.
        }
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1330),
      appBar: AppBar(
        backgroundColor: const Color(0xFF163A70),
        foregroundColor: Colors.white,
        title: const Text('Camera check-in'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text(
              'Position your face in the frame, then take one photo. The app checks only for a smile cue; it cannot tell your mood.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: _error != null
                    ? Text(_error!, style: const TextStyle(color: Colors.white))
                    : controller == null || !controller.value.isInitialized
                    ? const CircularProgressIndicator()
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: CameraPreview(controller),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: controller == null || _busy || _error != null
                  ? null
                  : _captureAndCheck,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.camera_alt_outlined),
              label: Text(_busy ? 'Checking…' : 'Take photo and check'),
            ),
          ],
        ),
      ),
    );
  }
}
