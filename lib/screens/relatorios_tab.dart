import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/formatos.dart';
import '../config/env.dart';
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

  // Baixa o arquivo autenticado pela API e abre o compartilhamento do Android.
  Future<void> _compartilhar() async {
    // no navegador não tem pasta para salvar e compartilhar, então abre o arquivo numa aba
    if (kIsWeb || Env.usarMock) {
      final api = context.read<Repositorio>().api;
      await abrirLink(context, api.linkParaNavegador(r.url));
      return;
    }
    setState(() => _baixando = true);
    try {
      final bytes = await context.read<Repositorio>().api.baixarArquivo(r.url);
      final pasta = await getTemporaryDirectory();
      final nomeSeguro = r.titulo.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
      final nome = '${nomeSeguro.isEmpty ? 'relatorio' : nomeSeguro}.${r.formato}';
      final arquivo = File(p.join(pasta.path, nome));
      await arquivo.writeAsBytes(bytes, flush: true);

      await Share.shareXFiles([XFile(arquivo.path)], subject: r.titulo);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível baixar o relatório: $e')),
        );
      }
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
      onTap: _baixando ? null : _compartilhar,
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
