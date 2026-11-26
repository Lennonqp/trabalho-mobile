import '../core/formatos.dart';
import 'usuario.dart';

enum TipoProjeto { muda, psa }

extension TipoProjetoTexto on TipoProjeto {
  String get rotulo => this == TipoProjeto.muda ? 'Muda' : 'PSA';
}

class Projeto {
  final String id;
  final String nome;
  final TipoProjeto tipo;
  final String descricao;
  final String municipio;
  final DateTime? inicio;
  final DateTime? fimPrevisto;
  final NivelAcesso nivel;
  final List<Etapa> etapas;
  final List<Documento> documentos;

  const Projeto({
    required this.id,
    required this.nome,
    required this.tipo,
    this.descricao = '',
    this.municipio = '',
    this.inicio,
    this.fimPrevisto,
    this.nivel = NivelAcesso.aberto,
    this.etapas = const [],
    this.documentos = const [],
  });

  double get progresso {
    if (etapas.isEmpty) return 0;
    final feitas = etapas.where((e) => e.status == 'concluida').length;
    return feitas / etapas.length;
  }

  factory Projeto.fromJson(Map<String, dynamic> j) => Projeto(
        id: j['id'].toString(),
        nome: j['nome'] ?? '',
        tipo: j['tipo'] == 'psa' ? TipoProjeto.psa : TipoProjeto.muda,
        descricao: j['descricao'] ?? '',
        municipio: j['municipio'] ?? '',
        inicio: lerData(j['inicio']),
        fimPrevisto: lerData(j['fim_previsto']),
        nivel: nivelDeApi(j['nivel_acesso']),
        etapas: (j['etapas'] as List? ?? [])
            .map((e) => Etapa.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        documentos: (j['documentos'] as List? ?? [])
            .map((e) => Documento.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class Etapa {
  final String id;
  final String nome;
  final DateTime? inicio;
  final DateTime? fim;

  final String status;

  const Etapa({
    required this.id,
    required this.nome,
    this.inicio,
    this.fim,
    this.status = 'pendente',
  });

  bool get atrasada =>
      status != 'concluida' && fim != null && fim!.isBefore(DateTime.now());

  factory Etapa.fromJson(Map<String, dynamic> j) => Etapa(
        id: j['id'].toString(),
        nome: j['nome'] ?? '',
        inicio: lerData(j['inicio']),
        fim: lerData(j['fim']),
        status: j['status'] ?? 'pendente',
      );
}

class Documento {
  final String id;
  final String titulo;
  final String url;
  final String tipoArquivo;
  final NivelAcesso nivel;

  const Documento({
    required this.id,
    required this.titulo,
    required this.url,
    this.tipoArquivo = 'pdf',
    this.nivel = NivelAcesso.aberto,
  });

  factory Documento.fromJson(Map<String, dynamic> j) => Documento(
        id: j['id'].toString(),
        titulo: j['titulo'] ?? '',
        url: j['url'] ?? '',
        tipoArquivo: j['tipo'] ?? 'pdf',
        nivel: nivelDeApi(j['nivel_acesso']),
      );
}

class Propriedade {
  final String id;
  final String projetoId;
  final String nome;
  final String proprietario;
  final double? latitude;
  final double? longitude;
  final double? areaHectares;
  final NivelAcesso nivel;

  const Propriedade({
    required this.id,
    required this.projetoId,
    required this.nome,
    this.proprietario = '',
    this.latitude,
    this.longitude,
    this.areaHectares,
    this.nivel = NivelAcesso.aberto,
  });

  factory Propriedade.fromJson(Map<String, dynamic> j) => Propriedade(
        id: j['id'].toString(),
        projetoId: j['projeto_id'].toString(),
        nome: j['nome'] ?? '',
        proprietario: j['proprietario'] ?? '',
        latitude: lerDouble(j['latitude']),
        longitude: lerDouble(j['longitude']),
        areaHectares: lerDouble(j['area_ha']),
        nivel: nivelDeApi(j['nivel_acesso']),
      );
}

class Area {
  final String id;
  final String propriedadeId;
  final String nome;
  final String tipo;
  final List<List<double>> contorno;

  const Area({
    required this.id,
    required this.propriedadeId,
    required this.nome,
    this.tipo = '',
    this.contorno = const [],
  });

  factory Area.fromJson(Map<String, dynamic> j) => Area(
        id: j['id'].toString(),
        propriedadeId: j['propriedade_id'].toString(),
        nome: j['nome'] ?? '',
        tipo: j['tipo'] ?? '',
        contorno: (j['contorno'] as List? ?? [])
            .map((p) => (p as List).map((v) => (v as num).toDouble()).toList())
            .toList(),
      );
}

class PontoColeta {
  final String id;
  final String projetoId;
  final String propriedadeId;
  final String codigo;
  final String descricao;
  final double latitude;
  final double longitude;

  final String tipo;

  const PontoColeta({
    required this.id,
    required this.projetoId,
    required this.propriedadeId,
    required this.codigo,
    this.descricao = '',
    required this.latitude,
    required this.longitude,
    this.tipo = 'agua',
  });

  factory PontoColeta.fromJson(Map<String, dynamic> j) => PontoColeta(
        id: j['id'].toString(),
        projetoId: j['projeto_id'].toString(),
        propriedadeId: j['propriedade_id'].toString(),
        codigo: j['codigo'] ?? '',
        descricao: j['descricao'] ?? '',
        latitude: lerDouble(j['latitude']) ?? 0.0,
        longitude: lerDouble(j['longitude']) ?? 0.0,
        tipo: j['tipo'] ?? 'agua',
      );
}

class CamadaMapa {
  final String id;
  final String nome;

  final String tipo;
  final String? urlImagem;

  final List<double>? cantoNoroeste;
  final List<double>? cantoSudeste;

  final List<List<List<double>>> poligonos;
  final NivelAcesso nivel;

  const CamadaMapa({
    required this.id,
    required this.nome,
    required this.tipo,
    this.urlImagem,
    this.cantoNoroeste,
    this.cantoSudeste,
    this.poligonos = const [],
    this.nivel = NivelAcesso.aberto,
  });

  factory CamadaMapa.fromJson(Map<String, dynamic> j) {
    List<double>? canto(dynamic v) =>
        v == null ? null : (v as List).map((e) => (e as num).toDouble()).toList();
    return CamadaMapa(
      id: j['id'].toString(),
      nome: j['nome'] ?? '',
      tipo: j['tipo'] ?? 'poligonos',
      urlImagem: j['url_imagem'],
      cantoNoroeste: canto(j['canto_noroeste']),
      cantoSudeste: canto(j['canto_sudeste']),
      poligonos: (j['poligonos'] as List? ?? [])
          .map((pol) => (pol as List)
              .map((p) => (p as List).map((v) => (v as num).toDouble()).toList())
              .toList())
          .toList(),
      nivel: nivelDeApi(j['nivel_acesso']),
    );
  }
}
