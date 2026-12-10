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

  Uri _url(String caminho) {
    final base = Env.apiUrl.endsWith('/') ? Env.apiUrl.substring(0, Env.apiUrl.length - 1) : Env.apiUrl;
    final rota = caminho.startsWith('/') ? caminho : '/$caminho';
    return Uri.parse('$base$rota');
  }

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
    final cabecalhos = Map<String, String>.from(_cabecalhos);
    if (caminho == '/registros' && corpo['id_cliente'] != null) {
      cabecalhos['Idempotency-Key'] = corpo['id_cliente'].toString();
    }
    final resp = await _executar(() => _cliente.post(
          _url(caminho),
          headers: cabecalhos,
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

  @override
  String linkParaNavegador(String url) {
    final uri = Uri.parse(url);
    final destino = uri.hasScheme ? uri : _url(url);
    if (_token == null) return destino.toString();
    return destino.replace(queryParameters: {...destino.queryParameters, 'token': _token!}).toString();
  }

  @override
  Future<List<int>> baixarArquivo(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) throw const FalhaServidor('Endereço de arquivo inválido.');
    final destino = uri.hasScheme ? uri : _url(url);
    late http.Response response;
    try {
      response = await _cliente.get(destino, headers: {
        'Accept': '*/*',
        if (_token != null) 'Authorization': 'Bearer $_token',
      }).timeout(Env.timeout);
    } on SocketException {
      throw const FalhaRede();
    } on TimeoutException {
      throw const FalhaRede('A plataforma demorou demais para responder.');
    } on http.ClientException {
      throw const FalhaRede();
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    }
    if (response.statusCode == 401) throw const FalhaAutenticacao();
    if (response.statusCode == 403) throw const FalhaPermissao();
    if (response.statusCode >= 500) throw const FalhaRede('A plataforma está fora do ar.');
    throw FalhaServidor('Não foi possível baixar o arquivo (HTTP ${response.statusCode}).', codigo: response.statusCode);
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

    dynamic corpo;
    if (resp.bodyBytes.isNotEmpty) {
      try {
        corpo = jsonDecode(utf8.decode(resp.bodyBytes));
      } on FormatException {
        throw FalhaServidor('A API retornou uma resposta inválida.', codigo: resp.statusCode);
      }
    }

    switch (resp.statusCode) {
      case >= 200 && < 300:
        return corpo;
      case 401:
        throw const FalhaAutenticacao();
      case 403:
        throw const FalhaPermissao();
      case 409:
        final detalhe = corpo is Map ? (corpo['servidor'] ?? (corpo['detail'] is Map ? corpo['detail']['servidor'] : null)) : null;
        throw FalhaConflito(Map<String, dynamic>.from(detalhe ?? {}));
      case >= 500:
        throw const FalhaRede('A plataforma está fora do ar no momento.');
      default:
        final msg = corpo is Map ? (corpo['mensagem'] ?? corpo['message']) : null;
        throw FalhaServidor(msg?.toString() ?? 'Erro ${resp.statusCode}',
            codigo: resp.statusCode);
    }
  }
}
