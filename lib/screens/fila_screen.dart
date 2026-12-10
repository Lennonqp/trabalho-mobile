import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatos.dart';
import '../core/tema.dart';
import '../data/local/banco_local.dart';
import '../models/formulario.dart';
import '../services/auth_service.dart';
import '../services/conectividade_service.dart';
import '../services/sync_service.dart';
import '../widgets/comuns.dart';
import 'registro_screen.dart';

// Lista das coletas e o status de envio de cada uma
class FilaScreen extends StatefulWidget {
  const FilaScreen({super.key});

  @override
  State<FilaScreen> createState() => _FilaScreenState();
}

enum _Filtro { todas, pendentes, conflitos, enviadas }

class _FilaScreenState extends State<FilaScreen> {
  _Filtro _filtro = _Filtro.todas;

  List<StatusSync>? get _status => switch (_filtro) {
        _Filtro.todas => null,
        _Filtro.pendentes => [
            StatusSync.pendente,
            StatusSync.enviando,
            StatusSync.erro
          ],
        _Filtro.conflitos => [StatusSync.conflito],
        _Filtro.enviadas => [StatusSync.sincronizado],
      };

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncService>();
    final online = context.watch<ConectividadeService>().online;
    final banco = context.read<BancoLocal>();

    return Column(
      children: [
        Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sync.pendentes == 0
                                ? 'Nada aguardando envio'
                                : '${sync.pendentes} coleta(s) aguardando envio',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (sync.conflitos > 0)
                            Text('${sync.conflitos} com conflito para resolver',
                                style: const TextStyle(color: Tema.alerta)),
                          Text(
                            'Última sincronização: ${formatarDataHora(sync.ultimaSincronizacao)}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: (!online || sync.sincronizando)
                          ? null
                          : sync.sincronizar,
                      icon: sync.sincronizando
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.sync),
                      label: const Text('Sincronizar'),
                    ),
                  ],
                ),
                if (!online)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                        'O envio começa sozinho quando a internet voltar.',
                        style: TextStyle(fontSize: 12)),
                  ),
                if (sync.ultimoProblema != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(sync.ultimoProblema!,
                        style: const TextStyle(fontSize: 12, color: Tema.erro)),
                  ),
                // Sessão vencida: entra de novo SEM apagar as coletas pendentes
                if (sync.sessaoExpirada)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FilledButton.icon(
                      onPressed: () {
                        sync.ativar(false);
                        context.read<AuthService>().sair(apagarDadosLocais: false);
                      },
                      icon: const Icon(Icons.login),
                      label: const Text('Entrar de novo (as coletas continuam salvas)'),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final (f, rotulo) in [
                (_Filtro.todas, 'Todas'),
                (_Filtro.pendentes, 'Pendentes'),
                (_Filtro.conflitos, 'Conflitos'),
                (_Filtro.enviadas, 'Enviadas'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(rotulo),
                    selected: _filtro == f,
                    onSelected: (_) => setState(() => _filtro = f),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<RegistroCampo>>(
            future: banco.listarRegistros(status: _status),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final lista = snap.data!;
              if (lista.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Nenhuma coleta por aqui.',
                        textAlign: TextAlign.center),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.only(bottom: 88),
                itemCount: lista.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) => _ItemFila(lista[i]),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ItemFila extends StatelessWidget {
  const _ItemFila(this.r);
  final RegistroCampo r;

  @override
  Widget build(BuildContext context) {
    final detalhes = <String>[
      formatarDataHora(r.criadoEm),
      if (r.fotos.isNotEmpty) '${r.fotos.length} foto(s)',
      if (r.sincronizadoEm != null)
        'enviada em ${formatarDataHora(r.sincronizadoEm)}',
    ];
    return ListTile(
      title: Text(r.formularioTitulo),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(detalhes.join(' • '), style: const TextStyle(fontSize: 12)),
          if (r.ultimoErro != null && r.status != StatusSync.sincronizado)
            Text(r.ultimoErro!,
                style: const TextStyle(fontSize: 12, color: Tema.erro)),
        ],
      ),
      trailing: ChipStatus(r.status),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => RegistroScreen(idLocal: r.idLocal)),
      ),
    );
  }
}
