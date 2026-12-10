import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../config/env.dart';
import '../../core/erros.dart';
import 'plataforma_api.dart';

class PlataformaApiHttp implements PlataformaApi {
  PlataformaApiHttp({http.Client? cliente}) : _cliente = cliente ?? http.Client();

  final http.Client _cliente;
  String? _token;

  @override
  set token(String? valor) => _token = valor;

  Uri _url(String caminho) => Uri.parse('${Env.apiUrl}$caminho');

  Map<String, String> get _cabecalhos => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  @override
  Future<Map<String, dynamic>> login(String email, String senha) async {
    final resp = await _executar(() => _cliente.post(
          _url('/auth/login'),
          headers: _cabecalhos,
          body: jsonEncode({'email': email, 'senha': senha}),
        ));
    return Map<String, dynamic>.from(resp);
  }

  @override
  Future<dynamic> get(String caminho) =>
      _executar(() => _cliente.get(_url(caminho), headers: _cabecalhos));

  @override
  Future<Map<String, dynamic>> post(
      String caminho, Map<String, dynamic> corpo) async {
    final resp = await _executar(() => _cliente.post(
          _url(caminho),
          headers: _cabecalhos,
          body: jsonEncode(corpo),
        ));
    return Map<String, dynamic>.from(resp ?? {});
  }

  @override
  Future<String> enviarArquivo(List<int> bytes, String idCliente) async {
    final req = http.MultipartRequest('POST', _url('/arquivos'))
      ..headers.addAll({
        if (_token != null) 'Authorization': 'Bearer $_token',
        'Idempotency-Key': idCliente,
      })
      ..files.add(http.MultipartFile.fromBytes('arquivo', bytes,
          filename: '$idCliente.jpg'));

    final resp = await _executar(() async {
      final enviado = await _cliente.send(req);
      return http.Response.fromStream(enviado);
    });
    return (resp as Map)['url'] as String;
  }

  // Trata o timeout e transforma os códigos HTTP nos nossos erros
  Future<dynamic> _executar(Future<http.Response> Function() chamada) async {
    late http.Response resp;
    try {
      resp = await chamada().timeout(Env.timeout);
    } on SocketException {
      throw const FalhaRede();
    } on TimeoutException {
      throw const FalhaRede('A plataforma demorou demais para responder.');
    } on http.ClientException {
      throw const FalhaRede();
    }

    final corpo = resp.body.isEmpty ? null : jsonDecode(utf8.decode(resp.bodyBytes));

    switch (resp.statusCode) {
      case >= 200 && < 300:
        return corpo;
      case 401:
        throw const FalhaAutenticacao();
      case 403:
        throw const FalhaPermissao();
      case 409:
        throw FalhaConflito(Map<String, dynamic>.from(
            (corpo is Map ? corpo['servidor'] : null) ?? {}));
      case >= 500:
        throw const FalhaRede('A plataforma está fora do ar no momento.');
      default:
        final msg = corpo is Map ? (corpo['mensagem'] ?? corpo['message']) : null;
        throw FalhaServidor(msg?.toString() ?? 'Erro ${resp.statusCode}',
            codigo: resp.statusCode);
    }
  }
}
