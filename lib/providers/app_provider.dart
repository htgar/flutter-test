import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:path/path.dart' as p;
import 'package:doc_vault/models/models.dart';
import 'package:doc_vault/services/services.dart';
import '../objectbox.g.dart';

class AppProvider extends ChangeNotifier {
  static final AppProvider _instance = AppProvider._internal();
  factory AppProvider() => _instance;
  AppProvider._internal();

  late Store _store;
  late VectorDatabase _db;
  late StorageService _storage;
  late AIService _ai;
  late DocumentProcessor _processor;

  List<Document> _documents = [];
  List<Tag> _tags = [];
  List<ChatMessage> _chatHistory = [];
  bool _isInitialized = false;

  List<Document> get documents => _documents;
  List<Tag> get tags => _tags;
  List<ChatMessage> get chatHistory => _chatHistory;
  bool get isInitialized => _isInitialized;
  String get audioPath => _storage.audioPath;

  bool get aiIsInitialized => _ai.isInitialized;
  bool get aiIsLoading => _ai.isLoading;
  double get aiDownloadProgress => _ai.downloadProgress;
  String get aiStatus => _ai.status;

  Future<void> init() async {
    _storage = StorageService();
    await _storage.init();

    _store = await openStore();
    _db = VectorDatabase();
    await _db.init(_store);

    _ai = AIService();
    _ai.addListener(_onAIChanged);

    _processor = DocumentProcessor();

    _loadData();
    _isInitialized = true;
    notifyListeners();
  }

  void _onAIChanged() {
    notifyListeners();
  }

  Future<void> initAI() async {
    await _ai.init();
  }

  void _loadData() {
    _documents = _db.getAllDocuments();
    _tags = _db.tags.getAll();
    _chatHistory = _db.getChatHistory();
    notifyListeners();
  }

  Future<void> addDocumentFromFile(
      String filePath, String name, String fileType) async {
    final uuid = const Uuid().v4();
    final savedPath = await _storage.saveDocument(File(filePath), uuid);

    final content = await _processor.extractText(savedPath, fileType);

    final doc = Document(
      uuid: uuid,
      title: name,
      content: content,
      filePath: savedPath,
      fileType: fileType,
      embeddingText: '$name\n\n$content',
    );

    await _db.addDocument(doc);
    await _ai.embedDocument(doc);

    _documents = _db.getAllDocuments();
    notifyListeners();
  }

  Future<void> addTextNote(String title, String content) async {
    final uuid = const Uuid().v4();

    final doc = Document(
      uuid: uuid,
      title: title,
      content: content,
      filePath: '',
      fileType: 'txt',
      embeddingText: '$title\n\n$content',
    );

    await _db.addDocument(doc);
    await _ai.embedDocument(doc);

    _documents = _db.getAllDocuments();
    notifyListeners();
  }

  Future<void> addVoiceNote(String audioPath) async {
    final uuid = const Uuid().v4();
    final name = p.basename(audioPath);

    final doc = Document(
      uuid: uuid,
      title: 'Voice Note - $name',
      content: 'Voice recording (transcription not yet available)',
      filePath: audioPath,
      fileType: 'audio',
      embeddingText: 'Voice note recorded on ${DateTime.now()}',
    );

    await _db.addDocument(doc);

    _documents = _db.getAllDocuments();
    notifyListeners();
  }

  Future<void> deleteDocument(Document doc) async {
    await _storage.deleteDocument(doc.filePath);
    await _db.deleteDocument(doc.id);
    _documents = _db.getAllDocuments();
    notifyListeners();
  }

  Future<void> createTag(String name) async {
    final existing =
        _tags.where((t) => t.name.toLowerCase() == name.toLowerCase());
    if (existing.isNotEmpty) return;

    final tag = Tag(name: name);
    await _db.addTag(tag);
    _tags = _db.tags.getAll();
    notifyListeners();
  }

  Future<void> addTagToDocument(Document doc, Tag tag) async {
    await _db.addDocumentTag(doc, tag);
    _documents = _db.getAllDocuments();
    notifyListeners();
  }

  Future<void> removeTagFromDocument(Document doc, Tag tag) async {
    await _db.removeDocumentTag(doc, tag);
    _documents = _db.getAllDocuments();
    notifyListeners();
  }

  Future<void> addChatMessage(ChatMessage msg) async {
    await _db.addChatMessage(msg);
    _chatHistory = _db.getChatHistory();
    notifyListeners();
  }

  Future<String> askQuestion(String question, {String? filter}) async {
    return _ai.askQuestion(question, filter: filter);
  }

  Future<void> clearChatHistory() async {
    await _db.clearChatHistory();
    await _ai.reset();
    _chatHistory = [];
    notifyListeners();
  }
}
