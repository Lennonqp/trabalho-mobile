import '../core/formatos.dart';

enum SituacaoParametro { dentro, acima, abaixo, semReferencia }

// Limite do CONAMA. Vem da API, não coloquei nenhum valor fixo no app
class LimiteReferencia {
  final String parametro;
  final double? minimo;
  final double? maximo;
  final String fonte; // ex.: "CONAMA 357/2005 - Classe 2"

  const LimiteReferencia({
    required this.parametro,
    this.minimo,
    this.maximo,
    this.fonte = '',
  });

  factory LimiteReferencia.fromJson(Map<String, dynamic> j) => LimiteReferencia(
        parametro: j['parametro'] ?? '',
        minimo: lerDouble(j['minimo']),
        maximo: lerDouble(j['maximo']),
        fonte: j['fonte'] ?? '',
      );

  String get descricao {
    if (minimo != null && maximo != null) return '$minimo a $maximo';
    if (maximo != null) return 'até $maximo';
    if (minimo != null) return 'mínimo $minimo';
    return '-';
  }
}

class ResultadoParametro {
  final String parametro;
  final double? valor;
  final String unidade;
  final LimiteReferencia? limite;

  const ResultadoParametro({
    required this.parametro,
    this.valor,
    this.unidade = '',
    this.limite,
  });

  SituacaoParametro get situacao {
    if (valor == null || limite == null) return SituacaoParametro.semReferencia;
    if (limite!.maximo != null && valor! > limite!.maximo!) {
      return SituacaoParametro.acima;
    }
    if (limite!.minimo != null && valor! < limite!.minimo!) {
      return SituacaoParametro.abaixo;
    }
    return SituacaoParametro.dentro;
  }

  factory ResultadoParametro.fromJson(Map<String, dynamic> j) =>
      ResultadoParametro(
        parametro: j['parametro'] ?? '',
        valor: lerDouble(j['valor']),
        unidade: j['unidade'] ?? '',
        limite: j['limite'] == null
            ? null
            : LimiteReferencia.fromJson(Map<String, dynamic>.from(j['limite'])),
      );
}

class AnaliseAgua {
  final String id;
  final String pontoColetaId;
  final DateTime dataColeta;
  final String laboratorio;
  final String? urlLaudo;
  final List<ResultadoParametro> resultados;

  const AnaliseAgua({
    required this.id,
    required this.pontoColetaId,
    required this.dataColeta,
    this.laboratorio = '',
    this.urlLaudo,
    this.resultados = const [],
  });

  int get quantidadeForaDoLimite => resultados
      .where((r) =>
          r.situacao == SituacaoParametro.acima ||
          r.situacao == SituacaoParametro.abaixo)
      .length;

  factory AnaliseAgua.fromJson(Map<String, dynamic> j) => AnaliseAgua(
        id: j['id'].toString(),
        pontoColetaId: j['ponto_coleta_id'].toString(),
        dataColeta: lerData(j['data_coleta']) ?? DateTime.now(),
        laboratorio: j['laboratorio'] ?? '',
        urlLaudo: j['url_laudo'],
        resultados: (j['resultados'] as List? ?? [])
            .map((r) => ResultadoParametro.fromJson(Map<String, dynamic>.from(r)))
            .toList(),
      );
}
