import 'package:flutter/material.dart';

import '../core/formatos.dart';
import '../core/tema.dart';
import '../models/analise_agua.dart';
import 'projeto_screen.dart';

class AnaliseScreen extends StatelessWidget {
  const AnaliseScreen({super.key, required this.analise});

  final AnaliseAgua analise;

  @override
  Widget build(BuildContext context) {
    final fontes = analise.resultados
        .map((r) => r.limite?.fonte)
        .whereType<String>()
        .where((f) => f.isNotEmpty)
        .toSet();

    return Scaffold(
      appBar: AppBar(title: Text('Análise de ${formatarData(analise.dataColeta)}')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ListTile(
            leading: const Icon(Icons.biotech),
            title: Text(analise.laboratorio.isEmpty
                ? 'Laboratório não informado'
                : analise.laboratorio),
            subtitle: Text('Coleta em ${formatarData(analise.dataColeta)}'),
          ),
          if (analise.urlLaudo != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: OutlinedButton.icon(
                onPressed: () => abrirLink(context, analise.urlLaudo!),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Abrir laudo'),
              ),
            ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 18,
              columns: const [
                DataColumn(label: Text('Parâmetro')),
                DataColumn(label: Text('Resultado'), numeric: true),
                DataColumn(label: Text('Referência')),
                DataColumn(label: Text('Situação')),
              ],
              rows: analise.resultados.map((r) {
                final (texto, cor) = switch (r.situacao) {
                  SituacaoParametro.dentro => ('Dentro', Tema.verde),
                  SituacaoParametro.acima => ('Acima', Tema.erro),
                  SituacaoParametro.abaixo => ('Abaixo', Tema.alerta),
                  SituacaoParametro.semReferencia => ('Sem referência', Colors.grey),
                };
                return DataRow(cells: [
                  DataCell(Text(r.parametro)),
                  DataCell(Text(
                      '${r.valor?.toString() ?? '-'} ${r.unidade}'.trim())),
                  DataCell(Text(r.limite?.descricao ?? '-')),
                  DataCell(Text(texto,
                      style: TextStyle(color: cor, fontWeight: FontWeight.bold))),
                ]);
              }).toList(),
            ),
          ),
          if (fontes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Limites de referência: ${fontes.join('; ')}. '
                'Os valores de referência são definidos e validados pela equipe técnica responsável.',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ),
        ],
      ),
    );
  }
}
