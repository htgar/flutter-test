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

  static const bool _useNativeEmbeddings = false;
  static const String _chatSystemPrompt = '''
You are a helpful assistant for a local document storage app.
If document context is provided, use it when answering file-related questions.
If no document context is provided, answer as a normal general-purpose assistant.
Be concise and helpful.
''';

  CactusLM? _lm;
  final List<ChatMessage> _conversation = [];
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
          'https://huggingface.co/ggml-org/Qwen3-0.6B-GGUF/resolve/main/Qwen3-0.6B-Q4_0.gguf';

      final downloaded = await _lm!.download(
        modelUrl: modelUrl,
        modelFilename: 'Qwen3-0.6B-Q4_0.gguf',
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
        modelFilename: 'Qwen3-0.6B-Q4_0.gguf',
        // Keep completion-only mode to avoid iOS native crashes in sampler/logits.
        generateEmbeddings: false,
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
    if (_useNativeEmbeddings && _lm != null && _isInitialized) {
      try {
        return await _lm!.embedding(text, mode: 'local');
      } catch (e) {
        debugPrint('Cactus embedding failed: $e');
      }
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
    if (_lm == null || !_isInitialized) {
      throw StateError('AI model is not initialized');
    }

    final db = VectorDatabase();
    final context = StringBuffer();

    List<Document> relevantDocs;
    if (documentIds != null && documentIds.isNotEmpty) {
      relevantDocs = documentIds
          .map((id) => db.documents.get(id))
          .whereType<Document>()
          .toList();
    } else if (filter != null && filter.isNotEmpty) {
      relevantDocs = db.getDocumentsByType(filter);
    } else {
      final hasEmbeddings = db.embeddings.getAll().isNotEmpty;
      if (hasEmbeddings) {
        final queryEmbedding = await generateEmbedding(question);
        final similarDocs = db.similaritySearch(queryEmbedding, limit: 5);
        relevantDocs = similarDocs
            .map((e) => db.documents.get(e.key))
            .whereType<Document>()
            .toList();
      } else {
        relevantDocs = db.getAllDocuments().take(5).toList();
      }
    }

    for (final doc in relevantDocs.take(5)) {
      context.writeln('--- Document: ${doc.title} ---');
      context
          .writeln(doc.content.substring(0, doc.content.length.clamp(0, 2000)));
      context.writeln('');
    }
    final contextText = context.toString();
    final hasContext = contextText.trim().isNotEmpty;

    try {
      final modelUserPrompt =
          _buildModelUserPrompt(question, contextText, hasContext);
      final messages = <ChatMessage>[
        ChatMessage(role: 'system', content: _chatSystemPrompt),
        ..._conversation,
        ChatMessage(role: 'user', content: modelUserPrompt),
      ];

      final result = await _lm!.completion(
        messages,
        maxTokens: 500,
        temperature: 0.7,
        stopSequences: const ['<|im_end|>'],
      );

      final answer = result.text.trim();
      if (answer.isEmpty) {
        throw StateError('Model returned an empty response');
      }

      _conversation.add(ChatMessage(role: 'user', content: modelUserPrompt));
      _conversation.add(ChatMessage(role: 'assistant', content: answer));
      return answer;
    } catch (e) {
      debugPrint('Cactus query failed: $e');
      rethrow;
    }
  }

  String _buildModelUserPrompt(
      String question, String contextText, bool hasContext) {
    if (hasContext) {
      return '''Reference context from user documents:
$contextText

Question:
$question''';
    }

    return question;
  }

  Future<void> embedDocument(Document doc) async {
    final embedding = await generateEmbedding(doc.embeddingText);
    await VectorDatabase().saveEmbedding(doc.id, embedding);
  }

  Future<void> reset() async {
    _conversation.clear();
    if (_lm != null && _isInitialized) {
      try {
        await _lm!.rewind();
      } catch (e) {
        debugPrint('Cactus rewind failed: $e');
      }
    }
  }

  void unload() {
    _lm?.dispose();
    _lm = null;
    _conversation.clear();
    _isInitialized = false;
    _status = 'Not initialized';
    notifyListeners();
  }
}
