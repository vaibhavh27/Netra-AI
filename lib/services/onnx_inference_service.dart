import 'package:onnxruntime/onnxruntime.dart';

class OnnxInferenceService {
  late OrtSession session;

  Future<void> loadModel() async {
    session = await OrtSession.fromAsset('assets/models/yolo11n.onnx');
  }

  Future<List<DetectionResult>> runInference(List<double> inputTensor) async {
    final outputs = await session.run({'images': inputTensor});
    // Parse outputs to DetectionResult list
    return parseOutputs(outputs);
  }
}
