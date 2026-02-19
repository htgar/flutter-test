import 'package:objectbox/objectbox.dart';
import 'document.dart';

@Entity()
class Tag {
  @Id()
  int id = 0;

  String name;
  String color;
  int createdAt;

  final documents = ToMany<Document>();

  Tag({
    this.id = 0,
    required this.name,
    this.color = '#6750A4',
    int? createdAt,
  }) : createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  DateTime get createdAtDateTime =>
      DateTime.fromMillisecondsSinceEpoch(createdAt);
}
