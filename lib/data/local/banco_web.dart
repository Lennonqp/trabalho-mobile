import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/formulario.dart';
import 'banco_local.dart';

// Versão do banco para rodar no Chrome. Guarda tudo em JSON no
// armazenamento do navegador. Serve só para testes, não é criptografado.
class BancoWeb implements BancoLocal {
  static const _chaveRegistros = 'registros';
  static const _prefixoCache = 'cache:';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<Map<String, Map<String, Object?>>> _lerTodos() async {
    final texto = (await _prefs).getString(_chaveRegistros);
    if (texto == null) return {};
    final mapa = Map<String, dynamic>.from(jsonDecode(texto));
    return mapa.map((k, v) => MapEntry(k, Map<String, Object?>.from(v)));
  }

  Future<void> _gravarTodos(Map<String, Map<String, Object?>> todos) async {
    await (await _prefs).setString(_chaveRegistros, jsonEncode(todos));
  }

  @override
  Future<void> salvarRegistro(RegistroCampo r) async {
    final todos = await _lerTodos();
    todos[r.idLocal] = r.paraBanco();
    await _gravarTodos(todos);
  }

  @override
  Future<RegistroCampo?> buscarRegistro(String idLocal) async {
    final linha = (await _lerTodos())[idLocal];
    return linha == null ? null : RegistroCampo.doBanco(linha);
  }

  @override
  Future<List<RegistroCampo>> listarRegistros({
    List<StatusSync>? status,
    String? pontoColetaId,
  }) async {
    final lista = (await _lerTodos()).values.map(RegistroCampo.doBanco).where((r) {
      if (status != null && status.isNotEmpty && !status.contains(r.status)) {
        return false;
      }
      if (pontoColetaId != null && r.pontoColetaId != pontoColetaId) {
        return false;
      }
      return true;
    }).toList();
    lista.sort((a, b) => b.criadoEm.compareTo(a.criadoEm));
    return lista;
  }

  @override
  Future<Map<StatusSync, int>> contarPorStatus() async {
    final contagem = <StatusSync, int>{};
    for (final r in await listarRegistros()) {
      contagem[r.status] = (contagem[r.status] ?? 0) + 1;
    }
    return contagem;
  }

  @override
  Future<void> destravarEnviosInterrompidos() async {
    final todos = await _lerTodos();
    for (final linha in todos.values) {
      if (linha['status'] == StatusSync.enviando.name) {
        linha['status'] = StatusSync.pendente.name;
      }
    }
    await _gravarTodos(todos);
  }

  @override
  Future<void> excluirRegistro(RegistroCampo r) async {
    final todos = await _lerTodos();
    todos.remove(r.idLocal);
    await _gravarTodos(todos);
  }

  @override
  Future<void> salvarCache(String chave, dynamic conteudo) async {
    await (await _prefs).setString(
      '$_prefixoCache$chave',
      jsonEncode({
        'conteudo': conteudo,
        'atualizado_em': DateTime.now().toIso8601String(),
      }),
    );
  }

  @override
  Future<({dynamic conteudo, DateTime atualizadoEm})?> lerCache(
      String chave) async {
    final texto = (await _prefs).getString('$_prefixoCache$chave');
    if (texto == null) return null;
    final json = jsonDecode(texto);
    return (
      conteudo: json['conteudo'],
      atualizadoEm: DateTime.parse(json['atualizado_em'] as String),
    );
  }

  @override
  Future<void> limparTudo() async {
    final prefs = await _prefs;
    for (final chave in prefs.getKeys().toList()) {
      if (chave == _chaveRegistros || chave.startsWith(_prefixoCache)) {
        await prefs.remove(chave);
      }
    }
  }
}
