import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:basic_utils/basic_utils.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'auth_exception.dart';

class AIService {
  static Future<String> getResponse({
    required String serverUrl,
    required String accessToken,
    required String deviceId,
    required String privateKeyPem,
    required List<Map<String, dynamic>> messages,
  }) async {
    final timestamp = DateTime.now().toUtc().toIso8601String();
    final nonce = 'nonce_${_randomHex(16)}';
    final dataToSign = '$deviceId|$timestamp|$nonce';
    final signature = _signData(dataToSign, privateKeyPem);

    final url = '$serverUrl/api/chat';

    debugPrint('═══════════════════════════════════════');
    debugPrint('[Chat] 📤 REQUEST');
    debugPrint('[Chat] URL: $url');
    debugPrint('[Chat] Device: $deviceId');
    debugPrint('[Chat] Timestamp: $timestamp');
    debugPrint('[Chat] Nonce: $nonce');
    debugPrint('[Chat] Messages count: ${messages.length}');
    debugPrint('[Chat] Last message: ${messages.isNotEmpty ? messages.last['content']?.toString().substring(0, min(100, messages.last['content']?.toString().length ?? 0)) : 'N/A'}');
    debugPrint('───────────────────────────────────────');

    final response = await http.post(
      Uri.parse(url),
      headers: {
        'Content-Type': 'application/json',
        'x-access-token': accessToken,
        'x-device-id': deviceId,
        'x-timestamp': timestamp,
        'x-nonce': nonce,
        'x-signature': signature,
      },
      body: jsonEncode({'messages': messages}),
    );

    debugPrint('═══════════════════════════════════════');
    debugPrint('[Chat] 📥 RESPONSE');
    debugPrint('[Chat] Status: ${response.statusCode}');
    debugPrint('[Chat] Body: ${response.body.substring(0, min(500, response.body.length))}');
    debugPrint('═══════════════════════════════════════');

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data.containsKey('text')) {
        return data['text'] as String;
      }
      throw Exception('Réponse invalide du serveur');
    } else if (response.statusCode == 401) {
      throw AuthException('Session expirée. Veuillez réactiver l\'assistant dans les paramètres.');
    } else {
      String message;
      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        message = data['error'] ?? response.body;
      } catch (_) {
        message = response.body;
      }
      throw Exception('Erreur serveur (${response.statusCode}): $message');
    }
  }

  static Future<Map<String, String>> generateKeyPair() async {
    final keyPair = CryptoUtils.generateRSAKeyPair(keySize: 2048);
    final publicKey = keyPair.publicKey as RSAPublicKey;
    final privateKey = keyPair.privateKey as RSAPrivateKey;

    final publicPem = CryptoUtils.encodeRSAPublicKeyToPem(publicKey);
    final privatePem = CryptoUtils.encodeRSAPrivateKeyToPem(privateKey);

    return {'privateKey': privatePem, 'publicKey': publicPem};
  }

  static String _signData(String data, String privateKeyPem) {
    final privateKey = CryptoUtils.rsaPrivateKeyFromPem(privateKeyPem);
    final dataBytes = Uint8List.fromList(utf8.encode(data));
    final signature = CryptoUtils.rsaSign(privateKey, dataBytes);
    return base64Encode(signature);
  }

  static String _randomHex(int length) {
    final random = Random.secure();
    return List.generate(length, (_) => random.nextInt(16).toRadixString(16)).join();
  }
}
