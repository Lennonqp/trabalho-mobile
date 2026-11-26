import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/tema.dart';
import '../data/repositorio.dart';
import '../models/indicadores.dart';
import '../widgets/comuns.dart';

typedef _DadosDashboard = ({ResumoAtividades resumo, List<Indicador> indicadores});

// Aba de indicadores do projeto (AM-08)
class DashboardTab extends StatelessWidget {
  const DashboardTab({super.key, required this.projetoId});

  final String projetoId;

  @override
  Widget build(BuildContext context) {
    return CarregarConsulta<_DadosDashboard>(
      carregar: () => context.read<Repositorio>().indicadores(projetoId),
      construir: (context, dados) => ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const Titulo('Atividades de campo'),
          _ResumoAtividades(dados.resumo),
          const Titulo('Indicadores'),
          if (dados.indicadores.isEmpty)
            const ListTile(title: Text('Nenhum indicador disponível para o seu perfil.')),
          ...dados.indicadores.map((i) => _CartaoIndicador(i)),
        ],
      ),
    );
  }
}

class _ResumoAtividades extends StatelessWidget {
  const _ResumoAtividades(this.r);
  final ResumoAtividades r;

  @override
  Widget build(BuildContext context) {
    final percentual = r.planejadas == 0 ? 0.0 : r.realizadas / r.planejadas;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              width: 90,
              height: 90,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: percentual,
                    strokeWidth: 9,
                    color: Tema.verde,
                    backgroundColor: Tema.verdeClaro.withValues(alpha: 0.4),
                  ),
                  Center(
                    child: Text('${(percentual * 100).round()}%',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _numero('Planejadas', r.planejadas, Colors.blueGrey),
                  _numero('Realizadas', r.realizadas, Tema.verde),
                  _numero('Pendentes', r.pendentes, Tema.alerta),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _numero(String rotulo, int valor, Color cor) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Container(width: 10, height: 10, color: cor),
            const SizedBox(width: 8),
            Expanded(child: Text(rotulo)),
            Text('$valor', style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      );
}

class _CartaoIndicador extends StatelessWidget {
  const _CartaoIndicador(this.i);
  final Indicador i;

  static final _numero = NumberFormat.decimalPattern('pt_BR');

  @override
  Widget build(BuildContext context) {
    final perc = i.percentualMeta;
    final atingiu = perc != null && perc >= 1;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(i.nome, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(_numero.format(i.valor),
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(i.unidade),
                ),
                const Spacer(),
                if (i.meta != null)
                  Text('Meta: ${_numero.format(i.meta)}',
                      style: const TextStyle(color: Colors.grey)),
              ],
            ),
            if (perc != null) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: perc.clamp(0, 1).toDouble(),
                minHeight: 6,
                color: atingiu ? Tema.verde : Tema.azulAgua,
                backgroundColor: Colors.grey.shade200,
              ),
              const SizedBox(height: 2),
              Text(
                atingiu
                    ? 'Meta atingida'
                    : '${(perc * 100).round()}% da meta',
                style: TextStyle(
                    fontSize: 12, color: atingiu ? Tema.verde : Colors.grey),
              ),
            ],
            if (i.serie.length >= 2) ...[
              const SizedBox(height: 12),
              SizedBox(height: 120, child: _GraficoSerie(i.serie)),
            ],
          ],
        ),
      ),
    );
  }
}

class _GraficoSerie extends StatelessWidget {
  const _GraficoSerie(this.serie);
  final List<PontoSerie> serie;

  @override
  Widget build(BuildContext context) {
    return BarChart(
      BarChartData(
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= serie.length) return const SizedBox.shrink();
                return Text(serie[i].rotulo, style: const TextStyle(fontSize: 10));
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < serie.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: serie[i].valor,
                color: Tema.verde,
                width: 16,
                borderRadius: BorderRadius.circular(3),
              ),
            ]),
        ],
      ),
    );
  }
}
