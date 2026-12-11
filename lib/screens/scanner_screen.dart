// Ticket Scanner: point the camera at a printed ticket, read the numbers
// with on-device text recognition (ML Kit), and auto-fill the Checker.
// Honest limits: this reads PRINTED numbers. Ticket barcodes vary by
// state lottery terminal, so barcode decoding is NOT promised — if the
// scan fails, the user confirms/edits the numbers by hand before checking.
// On the web preview the scanner is unavailable (ML Kit is mobile-only).

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models.dart';

/// Parses printed ticket text into [5 whites, special], or null.
/// Strategy: look for a run of 6 numbers where the first 5 are distinct
/// whites in range and the 6th is the special ball in range; fall back to
/// the first 5 distinct in-range whites plus the next in-range special.
List<int>? parseTicketNumbers(String text, GameData game) {
  final all = RegExp(r'\d+')
      .allMatches(text)
      .map((m) => int.parse(m.group(0)!))
      .toList();
  for (var i = 0; i + 5 < all.length; i++) {
    final window = all.sublist(i, i + 6);
    final whites = window.sublist(0, 5);
    final special = window[5];
    if (whites.toSet().length == 5 &&
        whites.every((n) => n >= 1 && n <= game.whiteMax) &&
        special >= 1 &&
        special <= game.specialMax) {
      final sorted = [...whites]..sort();
      return [...sorted, special];
    }
  }
  final whites = <int>[];
  var specialIndex = -1;
  for (var i = 0; i < all.length; i++) {
    if (whites.length < 5) {
      if (all[i] >= 1 &&
          all[i] <= game.whiteMax &&
          !whites.contains(all[i])) {
        whites.add(all[i]);
      }
    } else if (all[i] >= 1 && all[i] <= game.specialMax) {
      specialIndex = i;
      break;
    }
  }
  if (whites.length == 5 && specialIndex >= 0) {
    final sorted = [...whites]..sort();
    return [...sorted, all[specialIndex]];
  }
  return null;
}

class ScannerScreen extends StatefulWidget {
  final GameData game;

  const ScannerScreen({super.key, required this.game});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  CameraController? _controller;
  String? _error;
  bool _busy = false;
  List<int>? _scanned;
  String? _scanNote;

  @override
  void initState() {
    super.initState();
    _startCamera();
  }

  Future<void> _startCamera() async {
    if (kIsWeb) {
      setState(() {
        _error = 'Ticket scanning needs a phone — text recognition is not '
            'available in the web preview. Use manual entry on the Checker tab.';
      });
      return;
    }
    final status = await Permission.camera.request();
    if (!mounted) return;
    if (!status.isGranted) {
      setState(() {
        _error = 'Camera permission is off, so the scanner cannot open. '
            'You can still enter numbers by hand on the Checker tab.';
      });
      return;
    }
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _error = 'No camera found on this device.');
        return;
      }
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) return;
      setState(() => _controller = controller);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not start the camera: $e');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _captureAndScan() async {
    final controller = _controller;
    if (controller == null || _busy) return;
    setState(() {
      _busy = true;
      _scanNote = null;
    });
    try {
      final photo = await controller.takePicture();
      final inputImage = InputImage.fromFilePath(photo.path);
      final recognizer =
          TextRecognizer(script: TextRecognitionScript.latin);
      final recognized = await recognizer.processImage(inputImage);
      await recognizer.close();
      final numbers = parseTicketNumbers(recognized.text, widget.game);
      if (!mounted) return;
      if (numbers == null) {
        setState(() {
          _busy = false;
          _scanNote = 'Could not read the numbers — try again with better '
              'light, holding the ticket flat, or enter them by hand.';
        });
        return;
      }
      setState(() {
        _busy = false;
        _scanned = numbers;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _scanNote = 'Scan failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(title: Text('Scan Ticket — ${widget.game.displayName}')),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            color: Colors.amber.shade100,
            child: const Text(
              'The scanner reads printed numbers only — it does not decode '
              'ticket barcodes (they vary by state). Always check the numbers '
              'below before tapping “Use these numbers”.',
              style: TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: openAppSettings,
                            icon: const Icon(Icons.settings),
                            label: const Text('Open app settings'),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Enter numbers manually instead'),
                          ),
                        ],
                      ),
                    ),
                  )
                : controller == null
                    ? const Center(child: CircularProgressIndicator())
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          CameraPreview(controller),
                          // Aim guide: hold the ticket numbers inside this frame.
                          Center(
                            child: Container(
                              width: 300,
                              height: 120,
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color: Colors.white, width: 2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          if (_busy)
                            const Center(
                                child: CircularProgressIndicator(
                                    color: Colors.white)),
                        ],
                      ),
          ),
          if (_scanNote != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_scanNote!, textAlign: TextAlign.center),
            ),
          if (_scanned != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  const Text(
                    'Scanned numbers — check them, then confirm:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 5; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Chip(label: Text('${_scanned![i]}')),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Chip(
                          label: Text('${_scanned![5]}'),
                          backgroundColor: Colors.red.shade100,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () =>
                            Navigator.of(context).pop(_scanned),
                        icon: const Icon(Icons.check),
                        label: const Text('Use these numbers'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: () =>
                            setState(() => _scanned = null),
                        child: const Text('Retake'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else if (controller != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: ElevatedButton.icon(
                onPressed: _busy ? null : _captureAndScan,
                icon: const Icon(Icons.camera_alt),
                label: const Text('Scan ticket'),
              ),
            ),
        ],
      ),
    );
  }
}
