import 'dart:convert';
import 'dart:math';
import 'package:doc_vault/models/models.dart';
import '../objectbox.g.dart';

class VectorDatabase {
  static final VectorDatabase _instance = VectorDatabase._internal();
  factory VectorDatabase() => _instance;
  VectorDatabase._internal();

  late Store _store;
  late Box<Document> _documentBox;
  late Box<Tag> _tagBox;
  late Box<ChatMessage> _chatBox;
  late Box<DocumentEmbedding> _embeddingBox;

  Future<void> init(Store store) async {
    _store = store;
    _documentBox = store.box<Document>();
    _tagBox = store.box<Tag>();
    _chatBox = store.box<ChatMessage>();
    _embeddingBox = store.box<DocumentEmbedding>();
  }

  Box<Document> get documents => _documentBox;
  Box<Tag> get tags => _tagBox;
  Box<ChatMessage> get chatMessages => _chatBox;
  Box<DocumentEmbedding> get embeddings => _embeddingBox;

  Future<Document> addDocument(Document doc) async {
    await _documentBox.putAsync(doc);
    return doc;
  }

  Future<void> updateDocument(Document doc) async {
    doc.updatedAt = DateTime.now().millisecondsSinceEpoch;
    await _documentBox.putAsync(doc);
  }

  Future<void> deleteDocument(int id) async {
    final doc = _documentBox.get(id);
    if (doc != null) {
      final embedding = _embeddingBox
          .query(DocumentEmbedding_.documentId.equals(id))
          .build()
          .findFirst();
      if (embedding != null) {
        _embeddingBox.remove(embedding.id);
      }
      _documentBox.remove(id);
    }
  }

  Future<Tag> addTag(Tag tag) async {
    await _tagBox.putAsync(tag);
    return tag;
  }

  Future<void> deleteTag(int id) async {
    _tagBox.remove(id);
  }

  Future<void> addDocumentTag(Document doc, Tag tag) async {
    doc.tags.add(tag);
    await _documentBox.putAsync(doc);
  }

  Future<void> removeDocumentTag(Document doc, Tag tag) async {
    doc.tags.remove(tag);
    await _documentBox.putAsync(doc);
  }

  List<Document> getAllDocuments() => _documentBox.getAll();

  List<Document> getDocumentsByType(String fileType) {
    return _documentBox
        .query(Document_.fileType.equals(fileType))
        .build()
        .find();
  }

  List<Document> getDocumentsByTag(int tagId) {
    final tag = _tagBox.get(tagId);
    if (tag == null) return [];
    return tag.documents.toList();
  }

  List<Document> searchDocuments(String query) {
    return _documentBox
        .query(Document_.title
            .contains(query, caseSensitive: false)
            .or(Document_.content.contains(query, caseSensitive: false)))
        .build()
        .find();
  }

  Future<void> saveEmbedding(int documentId, List<double> vector) async {
    final existing = _embeddingBox
        .query(DocumentEmbedding_.documentId.equals(documentId))
        .build()
        .findFirst();

    final embedding = DocumentEmbedding(
      id: existing?.id ?? 0,
      documentId: documentId,
      vector: jsonEncode(vector),
    );
    await _embeddingBox.putAsync(embedding);
  }

  List<double>? getEmbedding(int documentId) {
    final embedding = _embeddingBox
        .query(DocumentEmbedding_.documentId.equals(documentId))
        .build()
        .findFirst();
    if (embedding == null) return null;
    return List<double>.from(jsonDecode(embedding.vector));
  }

  List<MapEntry<int, double>> similaritySearch(List<double> queryVector,
      {int limit = 5}) {
    final results = <MapEntry<int, double>>[];

    final allEmbeddings = _embeddingBox.getAll();

    for (final embedding in allEmbeddings) {
      final vector = List<double>.from(jsonDecode(embedding.vector));
      final similarity = _cosineSimilarity(queryVector, vector);
      results.add(MapEntry(embedding.documentId, similarity));
    }

    results.sort((a, b) => b.value.compareTo(a.value));
    return results.take(limit).toList();
  }

  double _cosineSimilarity(List<double> a, List<double> b) {
    if (a.length != b.length) return 0;

    double dotProduct = 0;
    double normA = 0;
    double normB = 0;

    for (int i = 0; i < a.length; i++) {
      dotProduct += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }

    return dotProduct / (sqrt(normA) * sqrt(normB));
  }

  Future<void> addChatMessage(ChatMessage msg) async {
    await _chatBox.putAsync(msg);
  }

  List<ChatMessage> getChatHistory() => _chatBox.getAll();

  Future<void> clearChatHistory() async {
    _chatBox.removeAll();
  }
}
