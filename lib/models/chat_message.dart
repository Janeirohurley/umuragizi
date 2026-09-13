import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

part 'chat_message.g.dart';

@HiveType(typeId: 8)
enum MessageType { text, image, audio }

@HiveType(typeId: 10)
class ChatMessage extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final bool isUser;

  @HiveField(2)
  final MessageType type;

  @HiveField(3)
  final String? text;

  @HiveField(4)
  final String? filePath;

  @HiveField(5)
  final DateTime time;

  ChatMessage({
    String? id,
    required this.isUser,
    required this.type,
    this.text,
    this.filePath,
    required this.time,
  }) : id = id ?? const Uuid().v4();
}
