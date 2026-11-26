import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/formatos.dart';
import '../data/repositorio.dart';
import '../models/indicadores.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../widgets/comuns.dart';
import 'projeto_screen.dart';

// Relatórios gerados pela plataforma (AM-09)
class RelatoriosTab extends StatelessWidget {
  const RelatoriosTab({super.key, required this.projetoId});

  final String projetoId;

  @override
  Widget build(BuildContext context) {
    final usuario = context.read<AuthService>().usuario!;
    return CarregarConsulta<List<Relatorio>>(
      carregar: () => context.read<Repositorio>().relatorios(projetoId),
      vazio: 'Nenhum relatório disponível para este projeto.',
      construir: (context, lista) {
        final visiveis = lista.where((r) => usuario.podeAcessar(r.nivel)).toList();
        return ListView(
          children: visiveis.map((r) => _ItemRelatorio(r)).toList(),
        );
      },
    );
  }
}

class _ItemRelatorio extends StatefulWidget {
  const _ItemRelatorio(this.r);
  final Relatorio r;

  @override
  State<_ItemRelatorio> createState() => _ItemRelatorioState();
}

class _ItemRelatorioState extends State<_ItemRelatorio> {
  bool _baixando = false;

  Relatorio get r => widget.r;

  // Baixa o arquivo e abre o compartilhar do Android. Se não conseguir, manda o link
  Future<void> _compartilhar() async {
    setState(() => _baixando = true);
    try {
      final resp = await http.get(Uri.parse(r.url)).timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) throw Exception('HTTP ${resp.statusCode}');

      final pasta = await getTemporaryDirectory();
      final nome = '${r.titulo.replaceAll(RegExp(r'[^\w\- ]'), '').trim()}.${r.formato}';
      final arquivo = File(p.join(pasta.path, nome));
      await arquivo.writeAsBytes(resp.bodyBytes);

      await Share.shareXFiles([XFile(arquivo.path)], subject: r.titulo);
    } catch (_) {
      await Share.share('${r.titulo}\n${r.url}', subject: r.titulo);
    } finally {
      if (mounted) setState(() => _baixando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final excel = r.formato == 'xlsx' || r.formato == 'xls';
    return ListTile(
      leading: Icon(excel ? Icons.table_chart : Icons.picture_as_pdf,
          color: excel ? Colors.green.shade700 : Colors.red.shade700, size: 32),
      title: Text(r.titulo),
      subtitle: Row(children: [
        Text('${r.formato.toUpperCase()} • ${formatarData(r.geradoEm)}'),
        if (r.nivel == NivelAcesso.sigiloso) ...[
          const SizedBox(width: 6),
          const SeloSigiloso(),
        ],
      ]),
      onTap: () => abrirLink(context, r.url),
      trailing: _baixando
          ? const SizedBox(
              width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : IconButton(
              tooltip: 'Compartilhar',
              icon: const Icon(Icons.share),
              onPressed: _compartilhar,
            ),
    );
  }
}
