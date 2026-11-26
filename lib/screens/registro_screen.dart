import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatos.dart';
import '../core/fotos.dart';
import '../core/tema.dart';
import '../data/local/banco_local.dart';
import '../data/repositorio.dart';
import '../models/formulario.dart';
import '../models/indicadores.dart';
import '../models/projeto.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../widgets/comuns.dart';
import 'formulario_screen.dart';
import 'ponto_screen.dart';

class RegistroScreen extends StatelessWidget {
  const RegistroScreen({super.key, required this.idLocal});

  final String idLocal;

  @override
  Widget build(BuildContext context) {
    context.watch<SyncService>(); // recarrega quando o status mudar
    return FutureBuilder<RegistroCampo?>(
      future: context.read<BancoLocal>().buscarRegistro(idLocal),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done && !snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final r = snap.data;
        if (r == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Essa coleta não está mais no aparelho.')),
          );
        }
        return _DetalheRegistro(r);
      },
    );
  }
}

class _DetalheRegistro extends StatefulWidget {
  const _DetalheRegistro(this.r);
  final RegistroCampo r;

  @override
  State<_DetalheRegistro> createState() => _DetalheRegistroState();
}

class _DetalheRegistroState extends State<_DetalheRegistro> {
  Map<String, String> _rotulos = {};
  FormularioCampo? _formulario;

  RegistroCampo get r => widget.r;

  @override
  void initState() {
    super.initState();
    _carregarFormulario();
  }

  Future<void> _carregarFormulario() async {
    FormularioCampo? f;
    if (r.formularioId == 'analise_agua') {
      final base = formularioDeAnalise(const []);
      final extras = r.respostas.keys
          .where((k) => !base.campos.any((c) => c.chave == k))
          .map((k) => CampoFormulario(chave: k, rotulo: k, tipo: TipoCampo.numero));
      f = FormularioCampo(
        id: base.id,
        titulo: base.titulo,
        descricao: base.descricao,
        exigeGps: false,
        campos: [...base.campos, ...extras],
      );
    } else {
      try {
        final lista = await context.read<Repositorio>().formularios();
        f = lista.dados.where((x) => x.id == r.formularioId).firstOrNull;
      } catch (_) {
        f = null;
      }
    }
    if (!mounted) return;
    setState(() {
      _formulario = f;
      _rotulos = {for (final c in f?.campos ?? <CampoFormulario>[]) c.chave: c.rotulo};
    });
  }

  String _textoResposta(dynamic v) {
    if (v == null || (v is String && v.isEmpty)) return '-';
    if (v is bool) return v ? 'Sim' : 'Não';
    if (v is List) return v.isEmpty ? '-' : v.join(', ');
    final data = v is String && v.length == 10 ? DateTime.tryParse(v) : null;
    if (data != null) return formatarData(data);
    return v.toString();
  }

  Future<void> _editar() async {
    final f = _formulario;
    if (f == null) {
      mostrarMensagem(context,
          'Não foi possível carregar o formulário. Abra o app com internet uma vez.',
          erro: true);
      return;
    }
    PontoColeta? ponto;
    if (r.pontoColetaId != null) {
      try {
        final pts = await context.read<Repositorio>().pontos(r.projetoId);
        ponto = pts.dados.where((p) => p.id == r.pontoColetaId).firstOrNull;
      } catch (_) {}
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FormularioScreen(
          formulario: f,
          projetoId: r.projetoId,
          ponto: ponto,
          registroExistente: r,
        ),
      ),
    );
  }

  Future<void> _excluir() async {
    final enviada = r.status == StatusSync.sincronizado;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Excluir coleta do aparelho?'),
        content: Text(enviada
            ? 'Ela já está na plataforma. Só a cópia deste aparelho será apagada.'
            : 'Essa coleta ainda NÃO foi enviada. Se excluir, ela será perdida.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: Tema.erro),
              child: const Text('Excluir')),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    final navegador = Navigator.of(context);
    await context.read<SyncService>().excluir(r);
    navegador.pop();
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.read<AuthService>().usuario!;
    final sync = context.read<SyncService>();
    final podeEditar =
        usuario.podeColetarEmCampo && r.status != StatusSync.enviando &&
            r.status != StatusSync.conflito;

    return Scaffold(
      appBar: AppBar(
        title: Text(r.formularioTitulo),
        actions: [
          if (podeEditar)
            IconButton(
                tooltip: 'Editar',
                onPressed: _editar,
                icon: const Icon(Icons.edit)),
          IconButton(
              tooltip: 'Excluir do aparelho',
              onPressed: r.status == StatusSync.enviando ? null : _excluir,
              icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          ListTile(
            title: const Text('Situação'),
            trailing: ChipStatus(r.status),
            subtitle: r.ultimoErro != null && r.status != StatusSync.sincronizado
                ? Text(r.ultimoErro!, style: const TextStyle(color: Tema.erro))
                : null,
          ),
          if (r.status == StatusSync.erro)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: OutlinedButton.icon(
                onPressed: () => sync.tentarNovamente(r),
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar enviar de novo'),
              ),
            ),
          if (r.status == StatusSync.conflito) _PainelConflito(r, _rotulos, _textoResposta),
          const Titulo('Dados da coleta'),
          _linha('Coletado em', formatarDataHora(r.criadoEm)),
          _linha('Responsável', r.autorNome),
          _linha('Coordenada', formatarCoordenada(r.latitude, r.longitude)),
          if (r.precisaoMetros != null)
            _linha('Precisão', '${r.precisaoMetros!.toStringAsFixed(0)} m'),
          _linha('Sincronizado em', formatarDataHora(r.sincronizadoEm)),
          if (r.idServidor != null)
            _linha('Código na plataforma', '${r.idServidor} (versão ${r.versao})'),
          const Titulo('Respostas'),
          ...r.respostas.entries.map((e) =>
              _linha(_rotulos[e.key] ?? e.key, _textoResposta(e.value))),
          if (r.fotos.isNotEmpty) ...[
            const Titulo('Fotos'),
            SizedBox(
              height: 130,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: r.fotos
                    .map((f) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Column(
                            children: [
                              MiniaturaFoto(f.caminhoLocal, enviada: f.enviada),
                              Icon(
                                f.enviada ? Icons.cloud_done : Icons.cloud_upload_outlined,
                                size: 16,
                                color: f.enviada ? Tema.verde : Colors.grey,
                              ),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          ],
          if (r.idServidor != null) ...[
            const Titulo('Histórico de alterações'),
            _Historico(idServidor: r.idServidor!),
          ],
        ],
      ),
    );
  }

  Widget _linha(String rotulo, String valor) => ListTile(
        dense: true,
        title: Text(rotulo, style: const TextStyle(color: Colors.grey)),
        subtitle: Text(valor,
            style: const TextStyle(fontSize: 15, color: Colors.black87)),
      );
}

// Mostra as diferenças entre a versão do celular e a do servidor
class _PainelConflito extends StatelessWidget {
  const _PainelConflito(this.r, this.rotulos, this.texto);

  final RegistroCampo r;
  final Map<String, String> rotulos;
  final String Function(dynamic) texto;

  @override
  Widget build(BuildContext context) {
    final sync = context.read<SyncService>();
    final servidor =
        Map<String, dynamic>.from(r.versaoServidor?['respostas'] ?? {});
    final chaves = {...r.respostas.keys, ...servidor.keys};
    final diferentes = chaves
        .where((k) => texto(r.respostas[k]) != texto(servidor[k]))
        .toList();

    return Card(
      color: Colors.orange.shade50,
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Conflito de versões',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text(
                'Alguém alterou este registro na plataforma enquanto você estava offline. '
                'Veja as diferenças e escolha qual versão vale.'),
            const SizedBox(height: 8),
            Table(
              columnWidths: const {0: FlexColumnWidth(1.2)},
              border: TableBorder.all(color: Colors.orange.shade200),
              children: [
                const TableRow(children: [
                  Padding(padding: EdgeInsets.all(6), child: Text('Campo', style: TextStyle(fontWeight: FontWeight.bold))),
                  Padding(padding: EdgeInsets.all(6), child: Text('No aparelho', style: TextStyle(fontWeight: FontWeight.bold))),
                  Padding(padding: EdgeInsets.all(6), child: Text('Na plataforma', style: TextStyle(fontWeight: FontWeight.bold))),
                ]),
                ...diferentes.map((k) => TableRow(children: [
                      Padding(padding: const EdgeInsets.all(6), child: Text(rotulos[k] ?? k)),
                      Padding(padding: const EdgeInsets.all(6), child: Text(texto(r.respostas[k]))),
                      Padding(padding: const EdgeInsets.all(6), child: Text(texto(servidor[k]))),
                    ])),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => sync.aceitarVersaoServidor(r),
                    child: const Text('Usar a da plataforma'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () => sync.manterVersaoLocal(r),
                    child: const Text('Manter a minha'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Historico extends StatefulWidget {
  const _Historico({required this.idServidor});
  final String idServidor;

  @override
  State<_Historico> createState() => _HistoricoState();
}

class _HistoricoState extends State<_Historico> {
  late final Future<Consulta<List<Alteracao>>> _futuro =
      context.read<Repositorio>().historico(widget.idServidor);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Consulta<List<Alteracao>>>(
      future: _futuro,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: LinearProgressIndicator(),
          );
        }
        if (snap.hasError || snap.data!.dados.isEmpty) {
          return const ListTile(
            title: Text('Histórico indisponível no momento.'),
            subtitle: Text('Ele é fornecido pela plataforma quando há conexão.'),
          );
        }
        final consulta = snap.data!;
        return Column(
          children: [
            AvisoCache(consulta),
            ...consulta.dados.map((a) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.history),
                  title: Text('${a.acao} por ${a.autor}'),
                  subtitle: Text(
                      '${formatarDataHora(a.data)}${a.detalhe.isEmpty ? '' : ' • ${a.detalhe}'}'),
                )),
          ],
        );
      },
    );
  }
}
