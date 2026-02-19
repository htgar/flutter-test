import 'dart:io';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:flutter/foundation.dart';

class DocumentProcessor {
  static final DocumentProcessor _instance = DocumentProcessor._internal();
  factory DocumentProcessor() => _instance;
  DocumentProcessor._internal();

  final _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

  Future<String> extractText(String filePath, String fileType) async {
    switch (fileType.toLowerCase()) {
      case 'pdf':
        return _extractPdfText(filePath);
      case 'txt':
        return _extractTextFile(filePath);
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'webp':
      case 'image':
        return _extractImageText(filePath);
      default:
        return '';
    }
  }

  Future<String> _extractPdfText(String filePath) async {
    try {
      final bytes = await File(filePath).readAsBytes();
      final document = PdfDocument(inputBytes: bytes);
      final text = PdfTextExtractor(document).extractText();
      document.dispose();
      return text;
    } catch (e) {
      debugPrint('PDF extraction error: $e');
      return '';
    }
  }

  Future<String> _extractTextFile(String filePath) async {
    try {
      return await File(filePath).readAsString();
    } catch (e) {
      debugPrint('Text file read error: $e');
      return '';
    }
  }

  Future<String> _extractImageText(String filePath) async {
    try {
      final inputImage = InputImage.fromFilePath(filePath);
      final recognizedText = await _textRecognizer.processImage(inputImage);
      return recognizedText.text;
    } catch (e) {
      debugPrint('Image OCR error: $e');
      return '';
    }
  }

  void dispose() {
    _textRecognizer.close();
  }
}
