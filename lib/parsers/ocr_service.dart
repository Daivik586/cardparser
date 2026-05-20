import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Service class that wraps ML Kit text recognition.
/// Returns raw extracted text for use by parsers.
class OcrService {
  static final TextRecognizer _recognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  /// Recognizes text from a given image file path.
  /// Returns raw OCR text string.
  static Future<String> recognizeText(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final RecognizedText result = await _recognizer.processImage(inputImage);
    return result.text;
  }

  /// Recognizes text from a File object.
  static Future<String> recognizeTextFromFile(File file) async {
    return recognizeText(file.path);
  }

  /// Dispose recognizer when done to free resources.
  static void dispose() {
    _recognizer.close();
  }
}
