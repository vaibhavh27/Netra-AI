import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'services/object_detection_service.dart';
import 'services/smart_announcer.dart';

List<CameraDescription> cameras = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize cameras
  cameras = await availableCameras();

  runApp(NetraAIApp());
}

class NetraAIApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Netra AI - Smart Navigation',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: CameraScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class CameraScreen extends StatefulWidget {
  @override
  _CameraScreenState createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? controller;
  final ObjectDetectionService _detectionService = ObjectDetectionService();
  final SmartAnnouncer _announcer = SmartAnnouncer();

  List<DetectedObject> _detectedObjects = [];
  bool _isProcessing = false;
  bool _isInitialized = false;
  String _statusMessage = 'Initializing...';

  @override
  void initState() {
    super.initState();
    _initializeEverything();
  }

  Future<void> _initializeEverything() async {
    try {
      setState(() {
        _statusMessage = 'Starting camera...';
      });

      // Initialize camera
      if (cameras.isNotEmpty) {
        controller = CameraController(
          cameras[0],
          ResolutionPreset.medium,
          enableAudio: false,
        );
        await controller!.initialize();

        setState(() {
          _statusMessage = 'Loading AI model...';
        });

        // Initialize AI services
        await _detectionService.loadModel();
        await _announcer.initialize();

        setState(() {
          _statusMessage = 'Starting AI detection...';
        });

        // Start image stream for AI processing
        controller!.startImageStream(_processImage);

        setState(() {
          _isInitialized = true;
          _statusMessage = 'Netra AI Ready! 🤖';
        });

        // Welcome announcement
        Future.delayed(Duration(seconds: 1), () {
          _announcer.speak('Netra AI is ready. Point your camera to detect objects.');
        });
      } else {
        setState(() {
          _statusMessage = 'No cameras found';
        });
      }
    } catch (e) {
      setState(() {
        _statusMessage = 'Error: $e';
      });
    }
  }

  void _processImage(CameraImage image) {
    if (_isProcessing) return;
    _isProcessing = true;

    // Run AI detection asynchronously
    Future.microtask(() async {
      try {
        final objects = _detectionService.detectObjects(image);

        if (mounted) {
          setState(() {
            _detectedObjects = objects;
          });
        }

        // Announce detected objects
        if (objects.isNotEmpty) {
          await _announcer.announceObjects(objects);
        }
      } catch (e) {
        print('Detection processing error: $e');
      } finally {
        _isProcessing = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Netra AI - Smart Navigation'),
        backgroundColor: Colors.blue.shade800,
        elevation: 0,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (!_isInitialized) {
      return _buildLoadingScreen();
    }

    if (controller == null || !controller!.value.isInitialized) {
      return _buildLoadingScreen();
    }

    return Stack(
      children: [
        // Camera preview (full screen)
        Positioned.fill(
          child: CameraPreview(controller!),
        ),

        // AI detection overlay
        Positioned.fill(
          child: CustomPaint(
            painter: BoundingBoxPainter(_detectedObjects),
          ),
        ),

        // Status panel (top)
        _buildStatusPanel(),

        // Detection info panel (bottom)
        _buildDetectionPanel(),

        // Volume off button (top-right)
        Positioned(
          top: 30,
          right: 20,
          child: IconButton(
            icon: Icon(Icons.volume_off, color: Colors.red),
            onPressed: () {
              _announcer.stop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Voice announcements paused')),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingScreen() {
    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
            ),
            SizedBox(height: 20),
            Text(
              _statusMessage,
              style: TextStyle(color: Colors.white, fontSize: 16),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusPanel() {
    return Positioned(
      top: 20,
      left: 20,
      right: 20,
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blue.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.camera_alt, color: Colors.blue, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'AI Detection: ${_detectedObjects.isEmpty ? "Scanning..." : "${_detectedObjects.length} objects found"}',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _detectedObjects.isNotEmpty ? Colors.green : Colors.orange,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _detectedObjects.isNotEmpty ? 'ACTIVE' : 'READY',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetectionPanel() {
    if (_detectedObjects.isEmpty) {
      return Positioned(
        bottom: 40,
        left: 20,
        right: 20,
        child: Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Point your camera at objects to detect them.\nNetra AI will announce what it sees.',
            style: TextStyle(color: Colors.white70, fontSize: 14),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Positioned(
      bottom: 40,
      left: 20,
      right: 20,
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.visibility, color: Colors.green, size: 18),
                SizedBox(width: 8),
                Text(
                  'Objects Detected:',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
            ..._detectedObjects.take(3).map((obj) => Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.blue,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${obj.label} (${(obj.confidence * 100).toInt()}%)',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            )).toList(),
            if (_detectedObjects.length > 3)
              Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  '...and ${_detectedObjects.length - 3} more',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    controller?.dispose();
    _detectionService.dispose();
    _announcer.dispose();
    super.dispose();
  }
}

// Custom painter for drawing bounding boxes around detected objects
class BoundingBoxPainter extends CustomPainter {
  final List<DetectedObject> objects;

  BoundingBoxPainter(this.objects);

  @override
  void paint(Canvas canvas, Size size) {
    if (objects.isEmpty) return;

    final paint = Paint()
      ..color = Colors.red
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final textPaint = Paint()
      ..color = Colors.red.withOpacity(0.8);

    for (final obj in objects) {
      // Draw bounding box
      final rect = Rect.fromLTWH(
        obj.boundingBox[0] * size.width,
        obj.boundingBox[1] * size.height,
        (obj.boundingBox[2] - obj.boundingBox[0]) * size.width,
        (obj.boundingBox[3] - obj.boundingBox[1]) * size.height,
      );

      canvas.drawRect(rect, paint);

      // Draw label with background
      final textSpan = TextSpan(
        text: '${obj.label} ${(obj.confidence * 100).toInt()}%',
        style: TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.bold,
          shadows: [
            Shadow(
              blurRadius: 4,
              color: Colors.black,
              offset: Offset(1, 1),
            ),
          ],
        ),
      );

      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      );

      textPainter.layout();

      // Draw label background
      final labelRect = Rect.fromLTWH(
        rect.left,
        rect.top - 25,
        textPainter.width + 8,
        20,
      );

      canvas.drawRect(labelRect, textPaint);

      // Draw label text
      textPainter.paint(canvas, Offset(rect.left + 4, rect.top - 22));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
