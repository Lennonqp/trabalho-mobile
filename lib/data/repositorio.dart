import '../core/erros.dart';
import '../models/analise_agua.dart';
import '../models/formulario.dart';
import '../models/indicadores.dart';
import '../models/projeto.dart';
import 'api/plataforma_api.dart';
import 'local/banco_local.dart';

class Consulta<T> {
  final T dados;
  final bool doCache;
  final DateTime atualizadoEm;

  const Consulta(this.dados, {this.doCache = false, required this.atualizadoEm});
}

// Busca os dados na API e salva no cache. Se estiver sem internet, usa o cache.
class Repositorio {
  Repositorio(this.api, this.banco);

  final PlataformaApi api;
  final BancoLocal banco;

  Future<Consulta<T>> _buscar<T>(
      String caminho, T Function(dynamic json) converter) async {
    try {
      final json = await api.get(caminho);
      await banco.salvarCache(caminho, json);
      return Consulta(converter(json), atualizadoEm: DateTime.now());
    } on FalhaRede {
      final cache = await banco.lerCache(caminho);
      if (cache == null) rethrow;
      return Consulta(converter(cache.conteudo),
          doCache: true, atualizadoEm: cache.atualizadoEm);
    }
  }

  List<T> _lista<T>(dynamic json, T Function(Map<String, dynamic>) fromJson) =>
      (json as List).map((e) => fromJson(Map<String, dynamic>.from(e))).toList();

  Future<Consulta<List<Projeto>>> projetos() =>
      _buscar('/projetos', (j) => _lista(j, Projeto.fromJson));

  Future<Consulta<Projeto>> projeto(String id) => _buscar(
      '/projetos/$id', (j) => Projeto.fromJson(Map<String, dynamic>.from(j)));

  Future<Consulta<List<Propriedade>>> propriedades(String projetoId) => _buscar(
      '/projetos/$projetoId/propriedades',
      (j) => _lista(j, Propriedade.fromJson));

  Future<Consulta<List<Area>>> areas(String propriedadeId) => _buscar(
      '/propriedades/$propriedadeId/areas', (j) => _lista(j, Area.fromJson));

  Future<Consulta<List<PontoColeta>>> pontos(String projetoId) => _buscar(
      '/projetos/$projetoId/pontos', (j) => _lista(j, PontoColeta.fromJson));

  Future<Consulta<List<CamadaMapa>>> camadas(String projetoId) => _buscar(
      '/projetos/$projetoId/camadas', (j) => _lista(j, CamadaMapa.fromJson));

  Future<Consulta<List<FormularioCampo>>> formularios() =>
      _buscar('/formularios', (j) => _lista(j, FormularioCampo.fromJson));

  // Baixa tudo de uma vez para poder usar no campo sem sinal
  Future<void> prepararParaCampo() async {
    await formularios();
    final lista = await projetos();
    for (final p in lista.dados) {
      await projeto(p.id);
      final props = await propriedades(p.id);
      for (final pr in props.dados) {
        await areas(pr.id);
      }
      final pts = await pontos(p.id);
      for (final pt in pts.dados) {
        await analises(pt.id);
      }
      await camadas(p.id);
      await indicadores(p.id);
      await relatorios(p.id);
    }
  }

  Future<Consulta<List<AnaliseAgua>>> analises(String pontoId) async {
    final c = await _buscar(
        '/pontos/$pontoId/analises', (j) => _lista(j, AnaliseAgua.fromJson));
    c.dados.sort((a, b) => b.dataColeta.compareTo(a.dataColeta));
    return c;
  }

  Future<Consulta<({ResumoAtividades resumo, List<Indicador> indicadores})>>
      indicadores(String projetoId) => _buscar(
            '/projetos/$projetoId/indicadores',
            (j) => (
              resumo: ResumoAtividades.fromJson(
                  Map<String, dynamic>.from(j['resumo'] ?? {})),
              indicadores: _lista(j['indicadores'] ?? [], Indicador.fromJson),
            ),
          );

  Future<Consulta<List<Relatorio>>> relatorios(String projetoId) => _buscar(
      '/projetos/$projetoId/relatorios', (j) => _lista(j, Relatorio.fromJson));

  Future<bool> moduloUnidadesModeloAtivo() async {
    try {
      final c = await _buscar('/modulos', (j) => j['unidades_modelo'] == true);
      return c.dados;
    } on FalhaApp {
      return false;
    }
  }

  Future<Consulta<List<UnidadeModelo>>> unidadesModelo(String projetoId) =>
      _buscar('/projetos/$projetoId/unidades-modelo',
          (j) => _lista(j, UnidadeModelo.fromJson));

  Future<void> criarUnidadeModelo({
    required String projetoId,
    required String propriedadeId,
    required String nome,
    required List<String> praticas,
  }) =>
      api.post('/unidades-modelo', {
        'projeto_id': projetoId,
        'propriedade_id': propriedadeId,
        'nome': nome,
        'praticas': praticas,
      });

  Future<void> adicionarAcompanhamento(String unidadeId, String observacao) =>
      api.post('/unidades-modelo/$unidadeId/acompanhamentos',
          {'observacao': observacao});

  Future<Consulta<List<Alteracao>>> historico(String idServidor) => _buscar(
      '/registros/$idServidor/historico', (j) => _lista(j, Alteracao.fromJson));
}
