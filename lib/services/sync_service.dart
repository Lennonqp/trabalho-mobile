import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/env.dart';
import '../core/erros.dart';
import '../core/fotos.dart';
import '../data/api/plataforma_api.dart';
import '../data/local/banco_local.dart';
import '../models/formulario.dart';
import 'conectividade_service.dart';

// Responsável por enviar a fila de coletas (AM-04).
// Primeiro envia as fotos, depois o registro. Se a internet cair no meio,
// na próxima vez continua de onde parou.
class SyncService extends ChangeNotifier {
  SyncService(this._api, this._banco, this._conectividade) {
    _conectividade.addListener(_aoMudarConexao);
    _timer = Timer.periodic(Env.intervaloSincronizacao, (_) => sincronizar());
    _iniciar();
  }

  final PlataformaApi _api;
  final BancoLocal _banco;
  final ConectividadeService _conectividade;
  Timer? _timer;

  bool _sincronizando = false;
  bool _sessaoExpirada = false;
  bool _ativo = false;
  DateTime? _ultimaSincronizacao;
  String? _ultimoProblema;
  Map<StatusSync, int> _contagem = {};

  // o token venceu: a fila para até a pessoa entrar de novo
  bool get sessaoExpirada => _sessaoExpirada;
  bool get sincronizando => _sincronizando;
  DateTime? get ultimaSincronizacao => _ultimaSincronizacao;
  String? get ultimoProblema => _ultimoProblema;

  int get pendentes =>
      (_contagem[StatusSync.pendente] ?? 0) +
      (_contagem[StatusSync.enviando] ?? 0) +
      (_contagem[StatusSync.erro] ?? 0);
  int get conflitos => _contagem[StatusSync.conflito] ?? 0;
  int get precisamAtencao => pendentes + conflitos;

  Future<void> _iniciar() async {
    await _banco.destravarEnviosInterrompidos();
    await atualizarContagem();
  }

  void ativar(bool valor) {
    _ativo = valor;
    if (valor) sincronizar();
  }

  void _aoMudarConexao() {
    if (_conectividade.online) sincronizar();
  }

  Future<void> atualizarContagem() async {
    _contagem = await _banco.contarPorStatus();
    notifyListeners();
  }

  Future<void> enfileirar(RegistroCampo registro) async {
    registro
      ..status = StatusSync.pendente
      ..ultimoErro = null
      ..tentativas = 0;
    await _banco.salvarRegistro(registro);
    await atualizarContagem();
    unawaited(sincronizar());
  }

  Future<void> sincronizar() async {
    if (_sincronizando || !_ativo || !_conectividade.online) return;
    _sincronizando = true;
    _ultimoProblema = null;
    _sessaoExpirada = false;
    notifyListeners();

    try {
      final fila = await _banco.listarRegistros(
          status: [StatusSync.pendente, StatusSync.erro]);
      for (final registro in fila.reversed) {
        if (!_conectividade.online) break;
        final continuar = await _enviar(registro);
        if (!continuar) break;
      }
      _ultimaSincronizacao = DateTime.now();
    } finally {
      _sincronizando = false;
      await atualizarContagem();
    }
  }

  Future<bool> _enviar(RegistroCampo original) async {
    var r = original..status = StatusSync.enviando;
    await _banco.salvarRegistro(r);
    notifyListeners();

    try {
      final fotos = [...r.fotos];
      for (var i = 0; i < fotos.length; i++) {
        if (fotos[i].enviada) continue;
        final List<int> bytes;
        try {
          bytes = await lerBytesFoto(fotos[i].caminhoLocal);
        } catch (_) {
          throw const FalhaApp('Uma das fotos não foi encontrada no aparelho.');
        }
        final url = await _api.enviarArquivo(bytes, '${r.idLocal}-foto$i');
        fotos[i] = fotos[i].comUrl(url);
        r = _copiarComFotos(r, fotos);
        await _banco.salvarRegistro(r);
      }
      final comFotos = r;

      final resp = await _api.post('/registros', comFotos.paraApi());
      comFotos
        ..status = StatusSync.sincronizado
        ..idServidor = resp['id']?.toString()
        ..versao = (resp['versao'] as int?) ?? 1
        ..sincronizadoEm =
            DateTime.tryParse(resp['sincronizado_em']?.toString() ?? '') ??
                DateTime.now()
        ..ultimoErro = null
        ..versaoServidor = null;
      await _banco.salvarRegistro(comFotos);
      return true;
    } on FalhaConflito catch (e) {
      r
        ..status = StatusSync.conflito
        ..versaoServidor = e.versaoServidor
        ..ultimoErro = e.mensagem;
      await _banco.salvarRegistro(r);
      return true;
    } on FalhaRede catch (e) {
      r
        ..status = StatusSync.pendente
        ..ultimoErro = e.mensagem;
      await _banco.salvarRegistro(r);
      _ultimoProblema = e.mensagem;
      return false;
    } on FalhaAutenticacao catch (e) {
      r.status = StatusSync.pendente;
      await _banco.salvarRegistro(r);
      _ultimoProblema = e.mensagem;
      _sessaoExpirada = true;
      return false;
    } on FalhaApp catch (e) {
      r
        ..status = StatusSync.erro
        ..tentativas = r.tentativas + 1
        ..ultimoErro = e.mensagem;
      await _banco.salvarRegistro(r);
      return true;
    } catch (e) {
      r
        ..status = StatusSync.erro
        ..tentativas = r.tentativas + 1
        ..ultimoErro = 'Erro inesperado: $e';
      await _banco.salvarRegistro(r);
      return true;
    }
  }

  RegistroCampo _copiarComFotos(RegistroCampo r, List<FotoCampo> fotos) =>
      RegistroCampo(
        idLocal: r.idLocal,
        formularioId: r.formularioId,
        formularioTitulo: r.formularioTitulo,
        projetoId: r.projetoId,
        pontoColetaId: r.pontoColetaId,
        respostas: r.respostas,
        latitude: r.latitude,
        longitude: r.longitude,
        precisaoMetros: r.precisaoMetros,
        fotos: fotos,
        criadoEm: r.criadoEm,
        autorId: r.autorId,
        autorNome: r.autorNome,
        status: r.status,
        tentativas: r.tentativas,
        ultimoErro: r.ultimoErro,
        idServidor: r.idServidor,
        versao: r.versao,
        sincronizadoEm: r.sincronizadoEm,
      );

  // Opções para resolver o conflito
  Future<void> manterVersaoLocal(RegistroCampo r) async {
    final versaoServidor = (r.versaoServidor?['versao'] as int?) ?? r.versao;
    r
      ..versao = versaoServidor
      ..versaoServidor = null;
    await enfileirar(r);
  }

  Future<void> aceitarVersaoServidor(RegistroCampo r) async {
    final servidor = r.versaoServidor ?? {};
    final atualizado = RegistroCampo(
      idLocal: r.idLocal,
      formularioId: r.formularioId,
      formularioTitulo: r.formularioTitulo,
      projetoId: r.projetoId,
      pontoColetaId: r.pontoColetaId,
      respostas: Map<String, dynamic>.from(servidor['respostas'] ?? r.respostas),
      latitude: r.latitude,
      longitude: r.longitude,
      precisaoMetros: r.precisaoMetros,
      fotos: r.fotos,
      criadoEm: r.criadoEm,
      autorId: r.autorId,
      autorNome: r.autorNome,
      status: StatusSync.sincronizado,
      idServidor: servidor['id']?.toString() ?? r.idServidor,
      versao: (servidor['versao'] as int?) ?? r.versao,
      sincronizadoEm: DateTime.now(),
    );
    await _banco.salvarRegistro(atualizado);
    await atualizarContagem();
  }

  Future<void> tentarNovamente(RegistroCampo r) => enfileirar(r);

  Future<void> excluir(RegistroCampo r) async {
    await _banco.excluirRegistro(r);
    await atualizarContagem();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _conectividade.removeListener(_aoMudarConexao);
    super.dispose();
  }
}
