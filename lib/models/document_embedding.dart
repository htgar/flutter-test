import 'package:objectbox/objectbox.dart';

@Entity()
class DocumentEmbedding {
  @Id()
  int id = 0;

  int documentId;
  String vector;

  DocumentEmbedding({
    this.id = 0,
    required this.documentId,
    required this.vector,
  });
}
