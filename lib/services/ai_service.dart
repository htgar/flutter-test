import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:cactus/cactus.dart' hide ChatMessage;
import 'package:cactus/types.dart' show ChatMessage;
import 'package:doc_vault/models/models.dart' hide ChatMessage;
import 'vector_database.dart';

class AIService extends ChangeNotifier {
  static final AIService _instance = AIService._internal();
  factory AIService() => _instance;
  AIService._internal();

  CactusLM? _lm;
  bool _isInitialized = false;
  bool _isLoading = false;
  double _downloadProgress = 0.0;
  String _status = 'Not initialized';

  bool get isInitialized => _isInitialized;
  bool get isLoading => _isLoading;
  double get downloadProgress => _downloadProgress;
  String get status => _status;

  Future<void> init({String? geminiApiKey}) async {
    if (_isInitialized) return;

    _isLoading = true;
    _status = 'Initializing...';
    notifyListeners();

    try {
      _lm = CactusLM();

      _status = 'Downloading model...';
      notifyListeners();

      const modelUrl =
          'https://huggingface.co/cactus-community/qwen3-0.6b-gguf/resolve/main/qwen3-0.6b-q4_0.gguf';

      final downloaded = await _lm!.download(
        modelUrl: modelUrl,
        modelFilename: 'qwen3-0.6b-q4_0.gguf',
        onProgress: (progress, status, isError) {
          if (progress != null) {
            _downloadProgress = progress;
            _status = 'Downloading: ${(progress * 100).toStringAsFixed(0)}%';
          } else if (isError) {
            _status = 'Download error: $status';
            debugPrint('Cactus download error: $status');
          } else {
            _status = status;
          }
          notifyListeners();
        },
      );

      if (!downloaded) {
        throw Exception('Failed to download model');
      }

      _status = 'Loading model...';
      notifyListeners();

      final initialized = await _lm!.init(
        modelFilename: 'qwen3-0.6b-q4_0.gguf',
        generateEmbeddings: true,
        threads: 4,
        onProgress: (progress, status, isError) {
          if (status.isNotEmpty) {
            _status = status;
          }
          notifyListeners();
        },
      );

      if (!initialized) {
        throw Exception('Failed to initialize model');
      }

      _isInitialized = true;
      _status = 'Ready';
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      debugPrint('Failed to initialize Cactus: $e');
      _status = 'Error: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<double>> generateEmbedding(String text) async {
    if (_lm == null || !_isInitialized) {
      return _generateLocalEmbedding(text);
    }

    try {
      return await _lm!.embedding(text, mode: 'local');
    } catch (e) {
      debugPrint('Cactus embedding failed: $e');
    }
    return _generateLocalEmbedding(text);
  }

  List<double> _generateLocalEmbedding(String text) {
    final dimensions = 384;
    final embedding = List<double>.filled(dimensions, 0.0);

    final words = text.toLowerCase().split(RegExp(r'\s+'));
    for (final word in words) {
      final hash = word.hashCode.abs();
      for (int i = 0; i < dimensions; i++) {
        embedding[i] += ((hash >> (i % 32)) & 1) * 0.01;
      }
    }

    double norm = 0;
    for (final v in embedding) {
      norm += v * v;
    }
    final normFactor = norm > 0 ? 1.0 / sqrt(norm) : 1.0;
    return embedding.map((v) => v * normFactor).toList();
  }

  Future<String> askQuestion(String question,
      {List<int>? documentIds, String? filter}) async {
    final db = VectorDatabase();
    final context = StringBuffer();

    final queryEmbedding = await generateEmbedding(question);
    final similarDocs = db.similaritySearch(queryEmbedding, limit: 5);

    List<Document> relevantDocs;
    if (documentIds != null && documentIds.isNotEmpty) {
      relevantDocs = documentIds
          .map((id) => db.documents.get(id))
          .whereType<Document>()
          .toList();
    } else if (filter != null && filter.isNotEmpty) {
      relevantDocs = db.getDocumentsByType(filter);
    } else {
      relevantDocs = similarDocs
          .map((e) => db.documents.get(e.key))
          .whereType<Document>()
          .toList();
    }

    for (final doc in relevantDocs.take(5)) {
      context.writeln('--- Document: ${doc.title} ---');
      context
          .writeln(doc.content.substring(0, doc.content.length.clamp(0, 2000)));
      context.writeln('');
    }

    if (_lm != null && _isInitialized) {
      try {
        final systemPrompt =
            '''You are a helpful assistant answering questions about documents in a document storage system.
Use the following document context to answer the user's question. If the answer is not in the context, say so.
Be concise and helpful.

Context:
$context''';

        final result = await _lm!.completion(
          [
            ChatMessage(role: 'system', content: systemPrompt),
            ChatMessage(role: 'user', content: question),
          ],
          maxTokens: 500,
          temperature: 0.7,
        );

        return result.text;
      } catch (e) {
        debugPrint('Cactus query failed: $e');
        return _generateLocalResponse(question, context.toString());
      }
    }

    return _generateLocalResponse(question, context.toString());
  }

  String _generateLocalResponse(String question, String context) {
    return '''Based on the documents in your library:

$context

---

I found relevant documents. Please wait for the AI model to finish loading for more detailed answers.

Your question was: "$question"
''';
  }

  Future<void> embedDocument(Document doc) async {
    final embedding = await generateEmbedding(doc.embeddingText);
    await VectorDatabase().saveEmbedding(doc.id, embedding);
  }

  void reset() {
    _lm?.rewind();
  }

  void unload() {
    _lm?.dispose();
    _isInitialized = false;
    _status = 'Not initialized';
    notifyListeners();
  }
}
