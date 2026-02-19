import 'package:objectbox/objectbox.dart';
import 'tag.dart';

@Entity()
class Document {
  @Id()
  int id = 0;

  String uuid;
  String title;
  String content;
  String filePath;
  String fileType;
  String embeddingText;
  int createdAt;
  int updatedAt;

  @Backlink('documents')
  final tags = ToMany<Tag>();

  Document({
    this.id = 0,
    required this.uuid,
    required this.title,
    required this.content,
    required this.filePath,
    required this.fileType,
    required this.embeddingText,
    int? createdAt,
    int? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch,
        updatedAt = updatedAt ?? DateTime.now().millisecondsSinceEpoch;

  DateTime get createdAtDateTime =>
      DateTime.fromMillisecondsSinceEpoch(createdAt);
  DateTime get updatedAtDateTime =>
      DateTime.fromMillisecondsSinceEpoch(updatedAt);
}
