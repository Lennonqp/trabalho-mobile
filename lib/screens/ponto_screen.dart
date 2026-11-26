import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatos.dart';
import '../core/tema.dart';
import '../data/local/banco_local.dart';
import '../data/repositorio.dart';
import '../models/analise_agua.dart';
import '../models/formulario.dart';
import '../models/projeto.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../widgets/comuns.dart';
import 'analise_screen.dart';
import 'formulario_screen.dart';
import 'registro_screen.dart';

class PontoScreen extends StatefulWidget {
  const PontoScreen({super.key, required this.ponto});

  final PontoColeta ponto;

  @override
  State<PontoScreen> createState() => _PontoScreenState();
}

class _PontoScreenState extends State<PontoScreen> {
  int _versaoTela = 0;

  bool get _ehAgua => widget.ponto.tipo == 'agua';

  Future<void> _novaColeta() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EscolherFormularioScreen(
          projetoId: widget.ponto.projetoId,
          ponto: widget.ponto,
        ),
      ),
    );
    setState(() => _versaoTela++);
  }

  Future<void> _registrarAnalise(List<AnaliseAgua> anteriores) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FormularioScreen(
          formulario: formularioDeAnalise(anteriores),
          projetoId: widget.ponto.projetoId,
          ponto: widget.ponto,
        ),
      ),
    );
    setState(() => _versaoTela++);
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.read<AuthService>().usuario!;
    final repo = context.read<Repositorio>();
    final pt = widget.ponto;

    return Scaffold(
      appBar: AppBar(title: Text('Ponto ${pt.codigo}')),
      body: Column(
        children: [
          const FaixaOffline(),
          Expanded(
            child: ListView(
              key: ValueKey(_versaoTela),
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                ListTile(
                  leading: Icon(_ehAgua ? Icons.water_drop : Icons.park,
                      color: _ehAgua ? Tema.azulAgua : Tema.verde),
                  title: Text(pt.descricao),
                  subtitle: Text(
                      'Tipo: ${pt.tipo} • ${formatarCoordenada(pt.latitude, pt.longitude)}'),
                ),
                if (usuario.podeColetarEmCampo)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: FilledButton.icon(
                      onPressed: _novaColeta,
                      icon: const Icon(Icons.edit_location_alt),
                      label: const Text('Nova coleta neste ponto'),
                    ),
                  ),
                if (_ehAgua) ...[
                  const Titulo('Análises de água'),
                  _SecaoAnalises(
                    ponto: pt,
                    podeRegistrar: usuario.podeRegistrarAnalise,
                    aoRegistrar: _registrarAnalise,
                  ),
                ],
                const Titulo('Coletas feitas neste aparelho'),
                _ColetasLocais(pontoId: pt.id),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SecaoAnalises extends StatefulWidget {
  const _SecaoAnalises({
    required this.ponto,
    required this.podeRegistrar,
    required this.aoRegistrar,
  });

  final PontoColeta ponto;
  final bool podeRegistrar;
  final void Function(List<AnaliseAgua> anteriores) aoRegistrar;

  @override
  State<_SecaoAnalises> createState() => _SecaoAnalisesState();
}

class _SecaoAnalisesState extends State<_SecaoAnalises> {
  late final Future<Consulta<List<AnaliseAgua>>> _futuro =
      context.read<Repositorio>().analises(widget.ponto.id);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Consulta<List<AnaliseAgua>>>(
      future: _futuro,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) return MensagemErro(erro: snap.error!);

        final consulta = snap.data!;
        final analises = consulta.dados;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AvisoCache(consulta),
            if (widget.podeRegistrar)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: OutlinedButton.icon(
                  onPressed: () => widget.aoRegistrar(analises),
                  icon: const Icon(Icons.science_outlined),
                  label: const Text('Registrar resultado de análise'),
                ),
              ),
            if (analises.isEmpty)
              const ListTile(
                  title: Text('Nenhuma análise registrada para este ponto.')),
            GraficoParametro(analises: analises),
            ...analises.map((a) => _ItemAnalise(a)),
          ],
        );
      },
    );
  }
}

class _ItemAnalise extends StatelessWidget {
  const _ItemAnalise(this.analise);
  final AnaliseAgua analise;

  @override
  Widget build(BuildContext context) {
    final fora = analise.quantidadeForaDoLimite;
    return ListTile(
      leading: Icon(
        fora == 0 ? Icons.check_circle : Icons.warning_amber,
        color: fora == 0 ? Tema.verde : Tema.alerta,
      ),
      title: Text('Coleta de ${formatarData(analise.dataColeta)}'),
      subtitle: Text(fora == 0
          ? 'Todos os parâmetros dentro da referência'
          : '$fora parâmetro(s) fora da referência'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AnaliseScreen(analise: analise)),
      ),
    );
  }
}

// Gráfico do parâmetro ao longo do tempo com a linha do limite
class GraficoParametro extends StatefulWidget {
  const GraficoParametro({super.key, required this.analises});
  final List<AnaliseAgua> analises;

  @override
  State<GraficoParametro> createState() => _GraficoParametroState();
}

class _GraficoParametroState extends State<GraficoParametro> {
  String? _parametro;

  @override
  Widget build(BuildContext context) {
    final ordenadas = [...widget.analises]
      ..sort((a, b) => a.dataColeta.compareTo(b.dataColeta));
    final parametros = {
      for (final a in ordenadas) ...a.resultados.map((r) => r.parametro)
    }.toList();
    if (parametros.isEmpty || ordenadas.length < 2) {
      return const SizedBox.shrink();
    }
    final selecionado = _parametro ?? parametros.first;

    final pontos = <FlSpot>[];
    LimiteReferencia? limite;
    String unidade = '';
    for (var i = 0; i < ordenadas.length; i++) {
      final r = ordenadas[i]
          .resultados
          .where((r) => r.parametro == selecionado)
          .firstOrNull;
      if (r?.valor != null) {
        pontos.add(FlSpot(i.toDouble(), r!.valor!));
        limite ??= r.limite;
        unidade = r.unidade;
      }
    }

    final ref = limite;
    final maximo = ref?.maximo;
    final minimo = ref?.minimo;
    final linhasLimite = <HorizontalLine>[
      if (maximo != null)
        HorizontalLine(
            y: maximo,
            color: Tema.erro,
            dashArray: [6, 4],
            label: HorizontalLineLabel(
                show: true, labelResolver: (_) => 'máx. $maximo')),
      if (minimo != null)
        HorizontalLine(
            y: minimo,
            color: Tema.alerta,
            dashArray: [6, 4],
            label: HorizontalLineLabel(
                show: true, labelResolver: (_) => 'mín. $minimo')),
    ];

    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 16, 8),
        child: Column(
          children: [
            DropdownButton<String>(
              value: selecionado,
              isExpanded: true,
              items: parametros
                  .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                  .toList(),
              onChanged: (v) => setState(() => _parametro = v),
            ),
            SizedBox(
              height: 180,
              child: LineChart(
                LineChartData(
                  extraLinesData: ExtraLinesData(horizontalLines: linhasLimite),
                  gridData: const FlGridData(show: true),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(
                        sideTitles:
                            SideTitles(showTitles: true, reservedSize: 40)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        getTitlesWidget: (v, _) {
                          final i = v.toInt();
                          if (i < 0 || i >= ordenadas.length) {
                            return const SizedBox.shrink();
                          }
                          final d = ordenadas[i].dataColeta;
                          return Text(
                              '${d.month.toString().padLeft(2, '0')}/${d.year % 100}',
                              style: const TextStyle(fontSize: 10));
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: pontos,
                      color: Tema.azulAgua,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                    ),
                  ],
                ),
              ),
            ),
            if (unidade.isNotEmpty)
              Text('Unidade: $unidade',
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
            if (ref != null)
              Text('Referência: ${ref.fonte}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}

class _ColetasLocais extends StatelessWidget {
  const _ColetasLocais({required this.pontoId});
  final String pontoId;

  @override
  Widget build(BuildContext context) {
    context.watch<SyncService>();
    return FutureBuilder<List<RegistroCampo>>(
      future: context.read<BancoLocal>().listarRegistros(pontoColetaId: pontoId),
      builder: (context, snap) {
        final lista = snap.data ?? [];
        if (lista.isEmpty) {
          return const ListTile(
              title: Text('Nenhuma coleta deste ponto no aparelho.'));
        }
        return Column(
          children: lista
              .map((r) => ListTile(
                    title: Text(r.formularioTitulo),
                    subtitle: Text(formatarDataHora(r.criadoEm)),
                    trailing: ChipStatus(r.status),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => RegistroScreen(idLocal: r.idLocal)),
                    ),
                  ))
              .toList(),
        );
      },
    );
  }
}

// Monta o formulário de análise usando os parâmetros das análises anteriores
FormularioCampo formularioDeAnalise(List<AnaliseAgua> anteriores) {
  final parametros = <String, String>{};
  for (final a in anteriores) {
    for (final r in a.resultados) {
      parametros.putIfAbsent(r.parametro, () => r.unidade);
    }
  }
  if (parametros.isEmpty) {
    parametros.addAll({
      'pH': '',
      'Oxigênio dissolvido': 'mg/L',
      'Turbidez': 'UNT',
      'DBO': 'mg/L',
      'Coliformes termotolerantes': 'NMP/100mL',
      'Nitrato': 'mg/L',
    });
  }

  return FormularioCampo(
    id: 'analise_agua',
    titulo: 'Resultado de análise de água',
    descricao: 'Lance os valores do laudo do laboratório.',
    exigeGps: false,
    minimoFotos: 0,
    campos: [
      const CampoFormulario(
          chave: 'data_coleta',
          rotulo: 'Data da coleta da amostra',
          tipo: TipoCampo.data,
          obrigatorio: true),
      const CampoFormulario(
          chave: 'laboratorio', rotulo: 'Laboratório', tipo: TipoCampo.texto),
      for (final e in parametros.entries)
        CampoFormulario(
          chave: e.key,
          rotulo: e.key,
          tipo: TipoCampo.numero,
          unidade: e.value.isEmpty ? null : e.value,
          minimo: 0,
        ),
      const CampoFormulario(
          chave: 'observacoes', rotulo: 'Observações', tipo: TipoCampo.textoLongo),
    ],
  );
}
