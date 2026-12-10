import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/env.dart';
import '../core/formatos.dart';
import '../core/tema.dart';
import '../data/repositorio.dart';
import '../models/projeto.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../widgets/comuns.dart';
import 'dashboard_tab.dart';
import 'ponto_screen.dart';
import 'propriedade_screen.dart';
import 'relatorios_tab.dart';
import 'unidades_modelo_screen.dart';

class ProjetoScreen extends StatefulWidget {
  const ProjetoScreen({super.key, required this.projetoId, required this.nome});

  final String projetoId;
  final String nome;

  @override
  State<ProjetoScreen> createState() => _ProjetoScreenState();
}

class _ProjetoScreenState extends State<ProjetoScreen> {
  bool _moduloUnidades = false;

  @override
  void initState() {
    super.initState();
    // verifica se o módulo de unidades modelo está ativo
    context.read<Repositorio>().moduloUnidadesModeloAtivo().then((ativo) {
      if (mounted) setState(() => _moduloUnidades = ativo);
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repositorio>();

    final abas = <(String, Widget)>[
      ('Resumo', _AbaResumo(projetoId: widget.projetoId)),
      (
        'Propriedades',
        CarregarConsulta<List<Propriedade>>(
          carregar: () => repo.propriedades(widget.projetoId),
          vazio: 'Nenhuma propriedade disponível para o seu perfil.',
          construir: (context, lista) => ListView(
            children: lista.map((p) => _ItemPropriedade(p)).toList(),
          ),
        ),
      ),
      (
        'Pontos de coleta',
        CarregarConsulta<List<PontoColeta>>(
          carregar: () => repo.pontos(widget.projetoId),
          vazio: 'Nenhum ponto de coleta cadastrado.',
          construir: (context, lista) => ListView(
            children: lista.map((p) => ItemPonto(p)).toList(),
          ),
        ),
      ),
      ('Indicadores', DashboardTab(projetoId: widget.projetoId)),
      ('Relatórios', RelatoriosTab(projetoId: widget.projetoId)),
      if (_moduloUnidades)
        ('Unidades modelo', UnidadesModeloTab(projetoId: widget.projetoId)),
    ];

    return DefaultTabController(
      key: ValueKey(abas.length),
      length: abas.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.nome),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: abas.map((a) => Tab(text: a.$1)).toList(),
          ),
        ),
        body: Column(
          children: [
            const FaixaOffline(),
            Expanded(
              child: TabBarView(children: abas.map((a) => a.$2).toList()),
            ),
          ],
        ),
      ),
    );
  }
}

class _AbaResumo extends StatelessWidget {
  const _AbaResumo({required this.projetoId});
  final String projetoId;

  @override
  Widget build(BuildContext context) {
    final usuario = context.read<AuthService>().usuario!;
    return CarregarConsulta<Projeto>(
      carregar: () => context.read<Repositorio>().projeto(projetoId),
      construir: (context, p) {
        final documentos =
            p.documentos.where((d) => usuario.podeAcessar(d.nivel)).toList();
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.descricao),
                  const SizedBox(height: 8),
                  Text('${p.tipo.rotulo} • ${p.municipio}',
                      style: const TextStyle(color: Colors.grey)),
                  Text(
                      'Vigência: ${formatarData(p.inicio)} a ${formatarData(p.fimPrevisto)}',
                      style: const TextStyle(color: Colors.grey)),
                ],
              ),
            ),
            const Titulo('Cronograma'),
            ...p.etapas.map((e) => ListTile(
                  dense: true,
                  leading: Icon(
                    switch (e.status) {
                      'concluida' => Icons.check_circle,
                      'em_andamento' => Icons.timelapse,
                      _ => Icons.radio_button_unchecked,
                    },
                    color: e.atrasada
                        ? Tema.erro
                        : e.status == 'concluida'
                            ? Tema.verde
                            : Colors.blueGrey,
                  ),
                  title: Text(e.nome),
                  subtitle: Text(
                      '${formatarData(e.inicio)} a ${formatarData(e.fim)}${e.atrasada ? ' • atrasada' : ''}'),
                )),
            const Titulo('Documentos'),
            if (documentos.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text('Nenhum documento disponível.'),
              ),
            ...documentos.map((d) => ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(d.titulo),
                  subtitle: d.nivel == NivelAcesso.sigiloso
                      ? const Align(
                          alignment: Alignment.centerLeft,
                          child: SeloSigiloso())
                      : Text(d.tipoArquivo.toUpperCase()),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => _compartilharDocumento(context, d),
                )),
          ],
        );
      },
    );
  }
}

class _ItemPropriedade extends StatelessWidget {
  const _ItemPropriedade(this.p);
  final Propriedade p;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.home_work_outlined)),
      title: Row(children: [
        Flexible(child: Text(p.nome)),
        if (p.nivel == NivelAcesso.sigiloso) ...[
          const SizedBox(width: 6),
          const SeloSigiloso(),
        ],
      ]),
      subtitle: Text(
          '${p.proprietario} • ${p.areaHectares?.toStringAsFixed(1) ?? '-'} ha'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PropriedadeScreen(propriedade: p)),
      ),
    );
  }
}

class ItemPonto extends StatelessWidget {
  const ItemPonto(this.ponto, {super.key});
  final PontoColeta ponto;

  @override
  Widget build(BuildContext context) {
    final agua = ponto.tipo == 'agua';
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: agua ? Tema.azulAgua : Tema.verde,
        foregroundColor: Colors.white,
        child: Icon(agua ? Icons.water_drop : Icons.park),
      ),
      title: Text('${ponto.codigo} — ${ponto.descricao}'),
      subtitle: Text(formatarCoordenada(ponto.latitude, ponto.longitude)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PontoScreen(ponto: ponto)),
      ),
    );
  }
}


Future<void> _compartilharDocumento(BuildContext context, Documento documento) async {
  // no navegador não tem pasta para salvar e compartilhar, então abre o arquivo numa aba
  if (kIsWeb || Env.usarMock) {
    final api = context.read<Repositorio>().api;
    await abrirLink(context, api.linkParaNavegador(documento.url));
    return;
  }
  try {
    final bytes = await context.read<Repositorio>().api.baixarArquivo(documento.url);
    final pasta = await getTemporaryDirectory();
    final extensao = documento.tipoArquivo.toLowerCase() == 'xlsx' ? 'xlsx' : 'pdf';
    final nomeSeguro = documento.titulo.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
    final arquivo = File(p.join(pasta.path, '${nomeSeguro.isEmpty ? 'documento' : nomeSeguro}.$extensao'));
    await arquivo.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles([XFile(arquivo.path)], subject: documento.titulo);
  } catch (e) {
    if (context.mounted) {
      mostrarMensagem(context, 'Não foi possível baixar o documento: $e', erro: true);
    }
  }
}

Future<void> abrirLink(BuildContext context, String url) async {
  bool ok;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok && context.mounted) {
    mostrarMensagem(context, 'Não foi possível abrir o arquivo.', erro: true);
  }
}
