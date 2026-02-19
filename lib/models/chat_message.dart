import 'package:objectbox/objectbox.dart';

@Entity()
class ChatMessage {
  @Id()
  int id = 0;

  String role;
  String content;
  int createdAt;
  String? documentFilter;

  ChatMessage({
    this.id = 0,
    required this.role,
    required this.content,
    this.documentFilter,
    int? createdAt,
  }) : createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  DateTime get createdAtDateTime =>
      DateTime.fromMillisecondsSinceEpoch(createdAt);
}
