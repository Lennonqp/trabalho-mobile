import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatos.dart';
import '../core/tema.dart';
import '../data/repositorio.dart';
import '../models/indicadores.dart';
import '../models/projeto.dart';
import '../services/auth_service.dart';
import '../widgets/comuns.dart';

// Unidades modelo de conservação de solo (AM-10).
// Só aparece se a API disser que o módulo está ativo.
class UnidadesModeloTab extends StatefulWidget {
  const UnidadesModeloTab({super.key, required this.projetoId});

  final String projetoId;

  @override
  State<UnidadesModeloTab> createState() => _UnidadesModeloTabState();
}

class _UnidadesModeloTabState extends State<UnidadesModeloTab> {
  int _versao = 0;

  Future<void> _nova() async {
    final criou = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FormNovaUnidade(projetoId: widget.projetoId),
    );
    if (criou == true) setState(() => _versao++);
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.read<AuthService>().usuario!;
    return Scaffold(
      body: CarregarConsulta<List<UnidadeModelo>>(
        key: ValueKey(_versao),
        carregar: () => context.read<Repositorio>().unidadesModelo(widget.projetoId),
        vazio: 'Nenhuma unidade modelo cadastrada neste projeto.',
        construir: (context, lista) => ListView(
          children: lista
              .map((u) => ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.terrain)),
                    title: Text(u.nome),
                    subtitle: Text(u.praticas.join(', ')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => UnidadeModeloScreen(unidade: u)),
                      );
                      if (mounted) setState(() => _versao++);
                    },
                  ))
              .toList(),
        ),
      ),
      floatingActionButton: usuario.podeEditarUnidadeModelo
          ? FloatingActionButton(
              heroTag: 'nova_unidade',
              tooltip: 'Cadastrar unidade modelo',
              onPressed: _nova,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

class _FormNovaUnidade extends StatefulWidget {
  const _FormNovaUnidade({required this.projetoId});
  final String projetoId;

  @override
  State<_FormNovaUnidade> createState() => _FormNovaUnidadeState();
}

class _FormNovaUnidadeState extends State<_FormNovaUnidade> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _praticas = <String>{};
  String? _propriedadeId;
  List<Propriedade> _propriedades = [];
  bool _salvando = false;

  final _opcoes = [
    'Terraceamento',
    'Plantio em nível',
    'Cobertura morta',
    'Adubação verde',
    'Bacia de contenção',
    'Cordão vegetado',
  ];

  @override
  void initState() {
    super.initState();
    context.read<Repositorio>().propriedades(widget.projetoId).then((c) {
      if (mounted) setState(() => _propriedades = c.dados);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    if (_praticas.isEmpty) {
      mostrarMensagem(context, 'Marque ao menos uma prática adotada.', erro: true);
      return;
    }
    setState(() => _salvando = true);
    try {
      await context.read<Repositorio>().criarUnidadeModelo(
            projetoId: widget.projetoId,
            propriedadeId: _propriedadeId!,
            nome: _nome.text.trim(),
            praticas: _praticas.toList(),
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        mostrarMensagem(context, mensagemDoErro(e), erro: true);
        setState(() => _salvando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom, left: 16, right: 16, top: 16),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Nova unidade modelo',
                  style: Theme.of(context).textTheme.titleMedium),
              const Text('O cadastro precisa de internet.',
                  style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nome,
                decoration: const InputDecoration(labelText: 'Nome da unidade *'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _propriedadeId,
                decoration: const InputDecoration(labelText: 'Propriedade *'),
                items: _propriedades
                    .map((p) => DropdownMenuItem(value: p.id, child: Text(p.nome)))
                    .toList(),
                onChanged: (v) => setState(() => _propriedadeId = v),
                validator: (v) => v == null ? 'Escolha a propriedade' : null,
              ),
              const SizedBox(height: 12),
              const Text('Práticas adotadas'),
              Wrap(
                spacing: 6,
                children: _opcoes
                    .map((o) => FilterChip(
                          label: Text(o),
                          selected: _praticas.contains(o),
                          onSelected: (s) => setState(
                              () => s ? _praticas.add(o) : _praticas.remove(o)),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _salvando ? null : _salvar,
                child: Text(_salvando ? 'Salvando...' : 'Cadastrar'),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class UnidadeModeloScreen extends StatefulWidget {
  const UnidadeModeloScreen({super.key, required this.unidade});
  final UnidadeModelo unidade;

  @override
  State<UnidadeModeloScreen> createState() => _UnidadeModeloScreenState();
}

class _UnidadeModeloScreenState extends State<UnidadeModeloScreen> {
  late final List<Acompanhamento> _acompanhamentos = [...widget.unidade.acompanhamentos];

  Future<void> _novoAcompanhamento() async {
    final controle = TextEditingController();
    final texto = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Novo acompanhamento'),
        content: TextField(
          controller: controle,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'O que foi observado na visita?'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, controle.text.trim()),
              child: const Text('Salvar')),
        ],
      ),
    );
    if (texto == null || texto.isEmpty || !mounted) return;

    try {
      await context.read<Repositorio>().adicionarAcompanhamento(widget.unidade.id, texto);
      if (!mounted) return;
      setState(() => _acompanhamentos.add(Acompanhamento(
            data: DateTime.now(),
            observacao: texto,
            autor: context.read<AuthService>().usuario!.nome,
          )));
    } catch (e) {
      if (mounted) mostrarMensagem(context, mensagemDoErro(e), erro: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.unidade;
    final usuario = context.read<AuthService>().usuario!;
    final lista = [..._acompanhamentos]..sort((a, b) => b.data.compareTo(a.data));

    return Scaffold(
      appBar: AppBar(title: Text(u.nome)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          const Titulo('Práticas adotadas'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: u.praticas
                  .map((p) => Chip(
                        label: Text(p),
                        avatar: const Icon(Icons.check, size: 16, color: Tema.verde),
                      ))
                  .toList(),
            ),
          ),
          const Titulo('Indicadores'),
          if (u.indicadores.isEmpty)
            const ListTile(title: Text('Ainda sem indicadores calculados.')),
          ...u.indicadores.entries.map((e) => ListTile(
                dense: true,
                title: Text(e.key),
                trailing: Text(e.value.toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              )),
          const Titulo('Acompanhamento'),
          if (lista.isEmpty) const ListTile(title: Text('Nenhum acompanhamento ainda.')),
          ...lista.map((a) => ListTile(
                leading: const Icon(Icons.event_note),
                title: Text(a.observacao),
                subtitle: Text('${formatarData(a.data)} • ${a.autor}'),
              )),
        ],
      ),
      floatingActionButton: usuario.podeEditarUnidadeModelo
          ? FloatingActionButton.extended(
              onPressed: _novoAcompanhamento,
              icon: const Icon(Icons.add_comment),
              label: const Text('Acompanhamento'),
            )
          : null,
    );
  }
}
