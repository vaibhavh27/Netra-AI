import 'package:flutter_tts/flutter_tts.dart';
import 'object_detection_service.dart';

class SmartAnnouncer {
  final FlutterTts _tts = FlutterTts();
  DateTime _lastAnnouncement = DateTime.now();
  String _lastAnnouncedObject = '';

  // Priority mapping: Lower number = Higher priority
  final Map<String, int> _objectPriorities = {
    // Safety Critical (Immediate announcement)
    'person': 1,
    'car': 1,
    'truck': 1,
    'bus': 1,
    'motorcycle': 1,
    'bicycle': 1,
    
    // Navigation Aids (High priority)
    'chair': 2,
    'bench': 2,
    'couch': 2,
    'bed': 2,
    'dining table': 2,
    'toilet': 2,
    'table': 2,
    
    // Obstacles (Medium priority)
    'backpack': 3,
    'suitcase': 3,
    'potted plant': 3,
    'bottle': 3,
    'cup': 3,
    'handbag': 3,
    'bag': 3,
    
    // General objects (Low priority)
    'book': 4,
    'cell phone': 4,
    'remote': 4,
    'clock': 4,
    'laptop': 4,
    'tv': 4,
  };

  Future<void> initialize() async {
    try {
      await _tts.setLanguage("en-US");
      await _tts.setSpeechRate(0.5); // slower, human‑like
      await _tts.setVolume(1.0);
      await _tts.setPitch(0.9);  // deeper tone
      print('✅ Smart Announcer initialized');
    } catch (e) {
      print('❌ TTS initialization error: $e');
    }
  }

  Future<void> announceObjects(List<DetectedObject> objects) async {
    if (objects.isEmpty) return;
    
    // Filter objects based on confidence and priority
    final importantObjects = _filterImportantObjects(objects);
    
    if (importantObjects.isEmpty) return;
    
    // Create announcement text
    final announcement = _createAnnouncement(importantObjects);
    
    if (announcement.isNotEmpty && _shouldAnnounce(announcement)) {
      await _speak(announcement);
      _lastAnnouncement = DateTime.now();
      _lastAnnouncedObject = announcement;
    }
  }

  // Public method for external use
  Future<void> speak(String text) async {
    await _speak(text);
  }

  List<DetectedObject> _filterImportantObjects(List<DetectedObject> objects) {
    // Filter by confidence threshold
    final confidentObjects = objects
        .where((obj) => obj.confidence > 0.6)
        .toList();
    
    // Sort by priority and confidence
    confidentObjects.sort((a, b) {
      final priorityA = _objectPriorities[a.label] ?? 5;
      final priorityB = _objectPriorities[b.label] ?? 5;
      
      if (priorityA != priorityB) {
        return priorityA.compareTo(priorityB); // Lower number = higher priority
      }
      return b.confidence.compareTo(a.confidence); // Higher confidence first
    });
    
    // Return top 2 priority objects
    return confidentObjects.take(2).toList();
  }

  String _createAnnouncement(List<DetectedObject> objects) {
    final announcements = <String>[];
    
    for (final obj in objects) {
      final direction = _getDirection(obj.boundingBox);
      final distance = _getDistance(obj.boundingBox);
      final objectName = _getObjectName(obj.label);
      
      announcements.add('$objectName $distance $direction');
    }
    
    return announcements.join(', ');
  }

  String _getDirection(List<double> bbox) {
    // bbox format: [left, top, right, bottom] (0-1 normalized)
    final centerX = (bbox[0] + bbox[2]) / 2;
    
    if (centerX < 0.3) return 'on your left';
    if (centerX > 0.7) return 'on your right';
    return 'ahead';
  }

  String _getDistance(List<double> bbox) {
    // Estimate distance based on bounding box area
    final area = (bbox[2] - bbox[0]) * (bbox[3] - bbox[1]);
    
    if (area > 0.25) return 'very close';
    if (area > 0.12) return 'close';
    if (area > 0.05) return 'nearby';
    return 'far';
  }

  String _getObjectName(String label) {
    // Convert technical labels to more natural speech
    switch (label.toLowerCase()) {
      case 'dining table':
        return 'table';
      case 'potted plant':
        return 'plant';
      case 'cell phone':
        return 'phone';
      case 'tv':
        return 'television';
      default:
        return label;
    }
  }

bool _shouldAnnounce(String announcement) {
  final now = DateTime.now();
  final timeSinceLast = now.difference(_lastAnnouncement);

  // Minimum 4 seconds between announcements
  if (timeSinceLast.inSeconds < 4) return false;

  // Don’t repeat same statement within 8 seconds
  if (announcement == _lastAnnouncedObject &&
      timeSinceLast.inSeconds < 8) return false;

  return true;
}


  Future<void> _speak(String text) async {
    try {
      print('🔊 Announcing: $text');
      await _tts.speak(text);
    } catch (e) {
      print('❌ TTS speak error: $e');
    }
  }

  Future<void> stop() async {
    await _tts.stop();
  }

  void dispose() {
    _tts.stop();
  }
}
