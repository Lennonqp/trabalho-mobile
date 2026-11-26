import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// Guarda o token e a senha do banco no armazenamento seguro do Android
class ArmazenamentoSeguro {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _chaveToken = 'token';
  static const _chaveUsuario = 'usuario';
  static const _chaveBanco = 'senha_banco';

  Future<String?> lerToken() => _storage.read(key: _chaveToken);

  Future<void> salvarSessao(String token, Map<String, dynamic> usuario) async {
    await _storage.write(key: _chaveToken, value: token);
    await _storage.write(key: _chaveUsuario, value: jsonEncode(usuario));
  }

  Future<Map<String, dynamic>?> lerUsuario() async {
    final texto = await _storage.read(key: _chaveUsuario);
    if (texto == null) return null;
    return Map<String, dynamic>.from(jsonDecode(texto));
  }

  Future<void> limparSessao() async {
    await _storage.delete(key: _chaveToken);
    await _storage.delete(key: _chaveUsuario);
  }

  // Na primeira vez gera uma senha aleatória para o banco local
  Future<String> senhaDoBanco() async {
    final existente = await _storage.read(key: _chaveBanco);
    if (existente != null) return existente;

    final aleatorio = Random.secure();
    final bytes = List<int>.generate(32, (_) => aleatorio.nextInt(256));
    final senha = base64UrlEncode(bytes);
    await _storage.write(key: _chaveBanco, value: senha);
    return senha;
  }
}
