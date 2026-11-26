import '../core/formatos.dart';
import 'usuario.dart';

class Indicador {
  final String id;
  final String projetoId;
  final String nome;
  final double valor;
  final double? meta;
  final String unidade;
  final List<PontoSerie> serie;

  const Indicador({
    required this.id,
    required this.projetoId,
    required this.nome,
    required this.valor,
    this.meta,
    this.unidade = '',
    this.serie = const [],
  });

  double? get percentualMeta =>
      (meta == null || meta == 0) ? null : (valor / meta!).clamp(0, 1.5).toDouble();

  factory Indicador.fromJson(Map<String, dynamic> j) => Indicador(
        id: j['id'].toString(),
        projetoId: j['projeto_id'].toString(),
        nome: j['nome'] ?? '',
        valor: lerDouble(j['valor']) ?? 0.0,
        meta: lerDouble(j['meta']),
        unidade: j['unidade'] ?? '',
        serie: (j['serie'] as List? ?? [])
            .map((p) => PontoSerie.fromJson(Map<String, dynamic>.from(p)))
            .toList(),
      );
}

class PontoSerie {
  final String rotulo;
  final double valor;

  const PontoSerie(this.rotulo, this.valor);

  factory PontoSerie.fromJson(Map<String, dynamic> j) =>
      PontoSerie(j['rotulo'] ?? '', lerDouble(j['valor']) ?? 0.0);
}

class ResumoAtividades {
  final int planejadas;
  final int realizadas;
  final int pendentes;

  const ResumoAtividades({
    this.planejadas = 0,
    this.realizadas = 0,
    this.pendentes = 0,
  });

  factory ResumoAtividades.fromJson(Map<String, dynamic> j) => ResumoAtividades(
        planejadas: j['planejadas'] ?? 0,
        realizadas: j['realizadas'] ?? 0,
        pendentes: j['pendentes'] ?? 0,
      );
}

class Relatorio {
  final String id;
  final String projetoId;
  final String titulo;
  final String formato; // 'pdf' ou 'xlsx'
  final String url;
  final DateTime? geradoEm;
  final NivelAcesso nivel;

  const Relatorio({
    required this.id,
    required this.projetoId,
    required this.titulo,
    required this.formato,
    required this.url,
    this.geradoEm,
    this.nivel = NivelAcesso.aberto,
  });

  factory Relatorio.fromJson(Map<String, dynamic> j) => Relatorio(
        id: j['id'].toString(),
        projetoId: j['projeto_id'].toString(),
        titulo: j['titulo'] ?? '',
        formato: j['formato'] ?? 'pdf',
        url: j['url'] ?? '',
        geradoEm: lerData(j['gerado_em']),
        nivel: nivelDeApi(j['nivel_acesso']),
      );
}

class UnidadeModelo {
  final String id;
  final String projetoId;
  final String propriedadeId;
  final String nome;
  final List<String> praticas;
  final List<Acompanhamento> acompanhamentos;
  final Map<String, double> indicadores;

  const UnidadeModelo({
    required this.id,
    required this.projetoId,
    required this.propriedadeId,
    required this.nome,
    this.praticas = const [],
    this.acompanhamentos = const [],
    this.indicadores = const {},
  });

  factory UnidadeModelo.fromJson(Map<String, dynamic> j) => UnidadeModelo(
        id: j['id'].toString(),
        projetoId: j['projeto_id'].toString(),
        propriedadeId: j['propriedade_id'].toString(),
        nome: j['nome'] ?? '',
        praticas:
            (j['praticas'] as List? ?? []).map((e) => e.toString()).toList(),
        acompanhamentos: (j['acompanhamentos'] as List? ?? [])
            .map((a) => Acompanhamento.fromJson(Map<String, dynamic>.from(a)))
            .toList(),
        indicadores: (j['indicadores'] as Map? ?? {}).map(
            (k, v) => MapEntry(k.toString(), lerDouble(v) ?? 0.0)),
      );
}

class Acompanhamento {
  final DateTime data;
  final String observacao;
  final String autor;

  const Acompanhamento({
    required this.data,
    required this.observacao,
    this.autor = '',
  });

  factory Acompanhamento.fromJson(Map<String, dynamic> j) => Acompanhamento(
        data: lerData(j['data']) ?? DateTime.now(),
        observacao: j['observacao'] ?? '',
        autor: j['autor'] ?? '',
      );
}

class Alteracao {
  final DateTime data;
  final String autor;
  final String acao;
  final String detalhe;

  const Alteracao({
    required this.data,
    required this.autor,
    required this.acao,
    this.detalhe = '',
  });

  factory Alteracao.fromJson(Map<String, dynamic> j) => Alteracao(
        data: lerData(j['data']) ?? DateTime.now(),
        autor: j['autor'] ?? '',
        acao: j['acao'] ?? '',
        detalhe: j['detalhe'] ?? '',
      );
}
