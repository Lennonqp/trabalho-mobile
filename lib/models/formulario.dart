import 'dart:convert';

import '../core/formatos.dart';

// Tipos de campo que podem vir nos formulários da plataforma
enum TipoCampo { texto, textoLongo, numero, inteiro, data, selecao, multiplaEscolha, simNao }

TipoCampo _tipoDeApi(String? v) => switch (v) {
      'texto_longo' => TipoCampo.textoLongo,
      'numero' || 'decimal' => TipoCampo.numero,
      'inteiro' => TipoCampo.inteiro,
      'data' => TipoCampo.data,
      'selecao' => TipoCampo.selecao,
      'multipla' => TipoCampo.multiplaEscolha,
      'sim_nao' || 'booleano' => TipoCampo.simNao,
      _ => TipoCampo.texto,
    };

class FormularioCampo {
  final String id;
  final String titulo;
  final String descricao;
  final List<String> projetosIds;
  final bool exigeGps;
  final int minimoFotos;
  final int versao;
  final List<CampoFormulario> campos;

  const FormularioCampo({
    required this.id,
    required this.titulo,
    this.descricao = '',
    this.projetosIds = const [],
    this.exigeGps = true,
    this.minimoFotos = 0,
    this.versao = 1,
    this.campos = const [],
  });

  factory FormularioCampo.fromJson(Map<String, dynamic> j) => FormularioCampo(
        id: j['id'].toString(),
        titulo: j['titulo'] ?? '',
        descricao: j['descricao'] ?? '',
        projetosIds:
            (j['projetos'] as List? ?? []).map((e) => e.toString()).toList(),
        exigeGps: j['exige_gps'] ?? true,
        minimoFotos: j['minimo_fotos'] ?? 0,
        versao: j['versao'] ?? 1,
        campos: (j['campos'] as List? ?? [])
            .map((c) => CampoFormulario.fromJson(Map<String, dynamic>.from(c)))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'titulo': titulo,
        'descricao': descricao,
        'projetos': projetosIds,
        'exige_gps': exigeGps,
        'minimo_fotos': minimoFotos,
        'versao': versao,
        'campos': campos.map((c) => c.toJson()).toList(),
      };
}

class CampoFormulario {
  final String chave;
  final String rotulo;
  final TipoCampo tipo;
  final bool obrigatorio;
  final List<String> opcoes;
  final double? minimo;
  final double? maximo;
  final String? unidade;
  final String? ajuda;

  const CampoFormulario({
    required this.chave,
    required this.rotulo,
    required this.tipo,
    this.obrigatorio = false,
    this.opcoes = const [],
    this.minimo,
    this.maximo,
    this.unidade,
    this.ajuda,
  });

  // Retorna a mensagem de erro ou null se estiver tudo certo
  String? validar(dynamic valor) {
    final vazio = valor == null ||
        (valor is String && valor.trim().isEmpty) ||
        (valor is List && valor.isEmpty);

    if (vazio) return obrigatorio ? 'Campo obrigatório' : null;

    if (tipo == TipoCampo.numero || tipo == TipoCampo.inteiro) {
      final n = lerDouble(valor);
      if (n == null) return 'Digite um número válido';
      if (tipo == TipoCampo.inteiro && n != n.roundToDouble()) {
        return 'Digite um número inteiro';
      }
      if (minimo != null && n < minimo!) return 'Valor mínimo: $minimo';
      if (maximo != null && n > maximo!) return 'Valor máximo: $maximo';
    }
    return null;
  }

  factory CampoFormulario.fromJson(Map<String, dynamic> j) => CampoFormulario(
        chave: j['chave'] ?? '',
        rotulo: j['rotulo'] ?? '',
        tipo: _tipoDeApi(j['tipo']),
        obrigatorio: j['obrigatorio'] ?? false,
        opcoes: (j['opcoes'] as List? ?? []).map((e) => e.toString()).toList(),
        minimo: lerDouble(j['minimo']),
        maximo: lerDouble(j['maximo']),
        unidade: j['unidade'],
        ajuda: j['ajuda'],
      );

  Map<String, dynamic> toJson() => {
        'chave': chave,
        'rotulo': rotulo,
        'tipo': switch (tipo) {
          TipoCampo.textoLongo => 'texto_longo',
          TipoCampo.multiplaEscolha => 'multipla',
          TipoCampo.simNao => 'sim_nao',
          _ => tipo.name,
        },
        'obrigatorio': obrigatorio,
        'opcoes': opcoes,
        'minimo': minimo,
        'maximo': maximo,
        'unidade': unidade,
        'ajuda': ajuda,
      };
}

// Status de cada coleta na fila de envio
enum StatusSync { rascunho, pendente, enviando, sincronizado, erro, conflito }

extension StatusSyncTexto on StatusSync {
  String get rotulo => switch (this) {
        StatusSync.rascunho => 'Rascunho',
        StatusSync.pendente => 'Aguardando envio',
        StatusSync.enviando => 'Enviando...',
        StatusSync.sincronizado => 'Sincronizado',
        StatusSync.erro => 'Erro no envio',
        StatusSync.conflito => 'Conflito',
      };
}

class FotoCampo {
  final String caminhoLocal;
  final double? latitude;
  final double? longitude;
  final DateTime tiradaEm;
  final String? urlRemota;

  const FotoCampo({
    required this.caminhoLocal,
    this.latitude,
    this.longitude,
    required this.tiradaEm,
    this.urlRemota,
  });

  bool get enviada => urlRemota != null;

  FotoCampo comUrl(String url) => FotoCampo(
        caminhoLocal: caminhoLocal,
        latitude: latitude,
        longitude: longitude,
        tiradaEm: tiradaEm,
        urlRemota: url,
      );

  factory FotoCampo.fromJson(Map<String, dynamic> j) => FotoCampo(
        caminhoLocal: j['caminho'] ?? '',
        latitude: lerDouble(j['lat']),
        longitude: lerDouble(j['lng']),
        tiradaEm: lerData(j['data']) ?? DateTime.now(),
        urlRemota: j['url'],
      );

  Map<String, dynamic> toJson() => {
        'caminho': caminhoLocal,
        'lat': latitude,
        'lng': longitude,
        'data': tiradaEm.toIso8601String(),
        'url': urlRemota,
      };
}

// Uma coleta feita em campo.
// O idLocal é gerado no celular e vai junto no envio, assim se mandar duas vezes
// a API sabe que é o mesmo registro e não duplica.
class RegistroCampo {
  final String idLocal;
  final String formularioId;
  final String formularioTitulo;
  final String projetoId;
  final String? pontoColetaId;
  final Map<String, dynamic> respostas;
  final double? latitude;
  final double? longitude;
  final double? precisaoMetros;
  final List<FotoCampo> fotos;
  final DateTime criadoEm;
  final String autorId;
  final String autorNome;

  StatusSync status;
  int tentativas;
  String? ultimoErro;
  String? idServidor;
  int versao;
  DateTime? sincronizadoEm;

  Map<String, dynamic>? versaoServidor;

  RegistroCampo({
    required this.idLocal,
    required this.formularioId,
    required this.formularioTitulo,
    required this.projetoId,
    this.pontoColetaId,
    required this.respostas,
    this.latitude,
    this.longitude,
    this.precisaoMetros,
    this.fotos = const [],
    required this.criadoEm,
    required this.autorId,
    required this.autorNome,
    this.status = StatusSync.pendente,
    this.tentativas = 0,
    this.ultimoErro,
    this.idServidor,
    this.versao = 0,
    this.sincronizadoEm,
    this.versaoServidor,
  });

  Map<String, dynamic> paraApi() => {
        'id_cliente': idLocal,
        'formulario_id': formularioId,
        'projeto_id': projetoId,
        'ponto_coleta_id': pontoColetaId,
        'respostas': respostas,
        'latitude': latitude,
        'longitude': longitude,
        'precisao_m': precisaoMetros,
        'fotos': fotos
            .map((f) => {
                  'url': f.urlRemota,
                  'lat': f.latitude,
                  'lng': f.longitude,
                  'data': f.tiradaEm.toIso8601String(),
                })
            .toList(),
        'coletado_em': criadoEm.toIso8601String(),
        'versao_base': versao,
      };

  Map<String, Object?> paraBanco() => {
        'id_local': idLocal,
        'formulario_id': formularioId,
        'formulario_titulo': formularioTitulo,
        'projeto_id': projetoId,
        'ponto_coleta_id': pontoColetaId,
        'respostas': jsonEncode(respostas),
        'latitude': latitude,
        'longitude': longitude,
        'precisao': precisaoMetros,
        'fotos': jsonEncode(fotos.map((f) => f.toJson()).toList()),
        'criado_em': criadoEm.toIso8601String(),
        'autor_id': autorId,
        'autor_nome': autorNome,
        'status': status.name,
        'tentativas': tentativas,
        'ultimo_erro': ultimoErro,
        'id_servidor': idServidor,
        'versao': versao,
        'sincronizado_em': sincronizadoEm?.toIso8601String(),
        'versao_servidor':
            versaoServidor == null ? null : jsonEncode(versaoServidor),
      };

  factory RegistroCampo.doBanco(Map<String, Object?> l) => RegistroCampo(
        idLocal: l['id_local'] as String,
        formularioId: l['formulario_id'] as String,
        formularioTitulo: (l['formulario_titulo'] as String?) ?? '',
        projetoId: l['projeto_id'] as String,
        pontoColetaId: l['ponto_coleta_id'] as String?,
        respostas: Map<String, dynamic>.from(
            jsonDecode((l['respostas'] as String?) ?? '{}')),
        latitude: (l['latitude'] as num?)?.toDouble(),
        longitude: (l['longitude'] as num?)?.toDouble(),
        precisaoMetros: (l['precisao'] as num?)?.toDouble(),
        fotos: (jsonDecode((l['fotos'] as String?) ?? '[]') as List)
            .map((f) => FotoCampo.fromJson(Map<String, dynamic>.from(f)))
            .toList(),
        criadoEm: DateTime.parse(l['criado_em'] as String),
        autorId: (l['autor_id'] as String?) ?? '',
        autorNome: (l['autor_nome'] as String?) ?? '',
        status: StatusSync.values.byName((l['status'] as String?) ?? 'pendente'),
        tentativas: (l['tentativas'] as int?) ?? 0,
        ultimoErro: l['ultimo_erro'] as String?,
        idServidor: l['id_servidor'] as String?,
        versao: (l['versao'] as int?) ?? 0,
        sincronizadoEm: lerData(l['sincronizado_em']),
        versaoServidor: l['versao_servidor'] == null
            ? null
            : Map<String, dynamic>.from(
                jsonDecode(l['versao_servidor'] as String)),
      );
}
