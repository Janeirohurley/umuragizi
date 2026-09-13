import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/chat_message.dart';
import '../services/ai_service.dart';
import '../services/auth_exception.dart';
import '../services/database_service.dart';
import '../providers/settings_provider.dart';

class ChatProvider extends ChangeNotifier {
  final List<ChatMessage> _messages = [];
  bool _isLoading = false;
  bool _isTyping = false;
  String? _error;
  bool _hasAuthError = false;

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get isLoading => _isLoading;
  bool get isTyping => _isTyping;
  String? get error => _error;
  bool get hasAuthError => _hasAuthError;

  /// Load chat history from Hive
  Future<void> loadHistory() async {
    try {
      _messages.clear();
      _messages.addAll(DatabaseService.getChatMessages());
      notifyListeners();
    } catch (e) {
      debugPrint('[Chat] Load history error: $e');
    }
  }

  Future<void> sendMessage({
    required String text,
    String? imagePath,
    required SettingsProvider settings,
  }) async {
    _error = null;
    _isLoading = true;
    _isTyping = true;
    notifyListeners();

    try {
      if (!settings.isConfigured) {
        throw Exception('Serveur non configuré. Allez dans Paramètres pour activer Umuragizi AI.');
      }

      final userMsg = ChatMessage(
        isUser: true,
        type: imagePath != null ? MessageType.image : MessageType.text,
        text: text,
        filePath: imagePath,
        time: DateTime.now(),
      );
      _messages.add(userMsg);
      await DatabaseService.addChatMessage(userMsg);
      notifyListeners();

      final apiMessages = <Map<String, dynamic>>[];
      for (var msg in _messages) {
        if (msg.isUser) {
          final content = msg.text ?? '(message vide)';
          apiMessages.add({'role': 'user', 'content': content});
        } else {
          apiMessages.add({'role': 'assistant', 'content': msg.text});
        }
      }

      debugPrint('═══════════════════════════════════════');
      debugPrint('[Chat] 📤 SENDING TO SERVER');
      debugPrint('[Chat] Server URL: ${settings.serverUrl}');
      debugPrint('[Chat] Device ID: ${settings.deviceId}');
      debugPrint('[Chat] Messages (${apiMessages.length}):');
      for (var i = 0; i < apiMessages.length; i++) {
        final m = apiMessages[i];
        final content = m['content']?.toString() ?? '';
        debugPrint('[Chat]   [$i] ${m['role']}: ${content.substring(0, content.length > 80 ? 80 : content.length)}');
      }
      debugPrint('───────────────────────────────────────');

      final responseText = await AIService.getResponse(
        serverUrl: settings.serverUrl,
        accessToken: settings.accessToken!,
        deviceId: settings.deviceId!,
        privateKeyPem: settings.privateKey!,
        messages: apiMessages,
      );

      debugPrint('[Chat] ✅ RESPONSE RECEIVED (${responseText.length} chars)');
      debugPrint('[Chat] Preview: ${responseText.substring(0, responseText.length > 200 ? 200 : responseText.length)}');
      debugPrint('═══════════════════════════════════════');

      final assistantMsg = ChatMessage(
        isUser: false,
        type: MessageType.text,
        text: responseText,
        time: DateTime.now(),
      );
      _messages.add(assistantMsg);
      await DatabaseService.addChatMessage(assistantMsg);
    } catch (e) {
      _error = e.toString();
      debugPrint('[Chat] ❌ ERROR: $e');

      if (e is AuthException) {
        _hasAuthError = true;
        final errorMsg = ChatMessage(
          isUser: false,
          type: MessageType.text,
          text: '🔐 ${e.message}',
          time: DateTime.now(),
        );
        _messages.add(errorMsg);
        await DatabaseService.addChatMessage(errorMsg);
      } else {
        final errorMsg = ChatMessage(
          isUser: false,
          type: MessageType.text,
          text: '⚠️ Erreur: ${e.toString()}',
          time: DateTime.now(),
        );
        _messages.add(errorMsg);
        await DatabaseService.addChatMessage(errorMsg);
      }
    } finally {
      _isLoading = false;
      _isTyping = false;
      notifyListeners();
    }
  }

  void addNonAIMessage({
    required String text,
    MessageType type = MessageType.text,
    String? filePath,
  }) {
    final msg = ChatMessage(
      isUser: true,
      type: type,
      text: text,
      filePath: filePath,
      time: DateTime.now(),
    );
    _messages.add(msg);
    DatabaseService.addChatMessage(msg);
    notifyListeners();
  }

  void editMessage(String id, String newText) {
    final idx = _messages.indexWhere((m) => m.id == id);
    if (idx == -1) return;
    final old = _messages[idx];
    _messages[idx] = ChatMessage(
      id: old.id,
      isUser: old.isUser,
      type: old.type,
      text: newText,
      filePath: old.filePath,
      time: old.time,
    );
    DatabaseService.addChatMessage(_messages[idx]);
    notifyListeners();
  }

  Future<void> deleteMessage(String id) async {
    _messages.removeWhere((m) => m.id == id);
    await DatabaseService.deleteChatMessage(id);
    notifyListeners();
  }

  static void copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
  }

  void clearError() {
    _error = null;
    _hasAuthError = false;
    notifyListeners();
  }

  void clearAuthError() {
    _hasAuthError = false;
    notifyListeners();
  }

  Future<void> clearChat() async {
    _messages.clear();
    await DatabaseService.clearChatMessages();
    notifyListeners();
  }

  Future<void> initializeGreeting(SettingsProvider settings) async {
    if (_messages.isNotEmpty) return;
    if (!settings.isConfigured) return;

    try {
      final responseText = await AIService.getResponse(
        serverUrl: settings.serverUrl,
        accessToken: settings.accessToken!,
        deviceId: settings.deviceId!,
        privateKeyPem: settings.privateKey!,
        messages: [
          {'role': 'user', 'content': 'Bonjour'},
        ],
      );

      final msg = ChatMessage(
        isUser: false,
        type: MessageType.text,
        text: responseText,
        time: DateTime.now(),
      );
      _messages.add(msg);
      await DatabaseService.addChatMessage(msg);
      notifyListeners();
    } catch (e) {
      // ignore greeting errors
    }
  }
}