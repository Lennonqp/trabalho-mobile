import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/env.dart';
import '../core/formatos.dart';
import '../core/tema.dart';
import '../data/api/plataforma_api.dart';
import '../data/api/plataforma_api_mock.dart';
import '../data/local/banco_local.dart';
import '../data/repositorio.dart';
import '../models/formulario.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/conectividade_service.dart';
import '../services/sync_service.dart';
import '../widgets/comuns.dart';

class PerfilScreen extends StatefulWidget {
  const PerfilScreen({super.key});

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  bool _preparando = false;

  Future<void> _prepararOffline() async {
    setState(() => _preparando = true);
    try {
      await context.read<Repositorio>().prepararParaCampo();
      if (mounted) {
        mostrarMensagem(context, 'Pronto! Os dados dos seus projetos estão salvos para uso sem internet.');
      }
    } catch (e) {
      if (mounted) mostrarMensagem(context, mensagemDoErro(e), erro: true);
    } finally {
      if (mounted) setState(() => _preparando = false);
    }
  }

  Future<void> _sair() async {
    final auth = context.read<AuthService>();
    final sync = context.read<SyncService>();
    final naoEnviados = await context.read<BancoLocal>().listarRegistros(status: [
      StatusSync.pendente,
      StatusSync.enviando,
      StatusSync.erro,
      StatusSync.conflito,
    ]);
    if (!mounted) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sair do aplicativo?'),
        content: Text(naoEnviados.isEmpty
            ? 'Os dados salvos neste aparelho serão apagados por segurança.'
            : 'ATENÇÃO: existem ${naoEnviados.length} coleta(s) que ainda não foram enviadas. '
                'Se sair agora, elas serão perdidas. Sincronize antes de sair.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
                foregroundColor: naoEnviados.isEmpty ? null : Tema.erro),
            child: Text(naoEnviados.isEmpty ? 'Sair' : 'Sair mesmo assim'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    sync.ativar(false);
    await auth.sair();
    await sync.atualizarContagem();
  }

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AuthService>().usuario!;
    final sync = context.watch<SyncService>();
    final conectividade = context.watch<ConectividadeService>();
    final api = context.read<PlataformaApi>();

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        ListTile(
          leading: CircleAvatar(
            radius: 26,
            child: Text(usuario.nome.isEmpty ? '?' : usuario.nome[0],
                style: const TextStyle(fontSize: 22)),
          ),
          title: Text(usuario.nome),
          subtitle: Text('${usuario.email}\n${usuario.perfil.rotulo}'),
          isThreeLine: true,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            switch (usuario.perfil) {
              Perfil.administrador =>
                'Acesso a todos os projetos, inclusive dados sigilosos.',
              Perfil.tecnico =>
                'Acesso aos projetos vinculados, com coleta em campo e dados sigilosos.',
              Perfil.empresa =>
                'Consulta dos projetos contratados, somente dados abertos.',
            },
            style: const TextStyle(color: Colors.grey),
          ),
        ),
        const Titulo('Uso offline'),
        ListTile(
          leading: Icon(conectividade.online ? Icons.wifi : Icons.wifi_off,
              color: conectividade.online ? Tema.verde : Tema.alerta),
          title: Text(conectividade.online ? 'Conectado' : 'Sem conexão'),
          subtitle: Text(
              'Última sincronização: ${formatarDataHora(sync.ultimaSincronizacao)}'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: (_preparando || !conectividade.online) ? null : _prepararOffline,
            icon: _preparando
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.download_for_offline),
            label: const Text('Baixar dados para ir a campo'),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text(
            'Faça isso antes de sair para áreas sem sinal: projetos, pontos, '
            'formulários e análises ficam guardados no aparelho.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ),
        if (Env.usarMock) ...[
          const Titulo('Modo de teste'),
          SwitchListTile(
            title: const Text('Simular aparelho sem internet'),
            subtitle: const Text('Para mostrar a coleta offline sem desligar o Wi-Fi.'),
            value: conectividade.modoOfflineSimulado,
            onChanged: (v) => conectividade.modoOfflineSimulado = v,
          ),
          ListTile(
            leading: const Icon(Icons.call_split),
            title: const Text('Simular edição na plataforma'),
            subtitle: const Text(
                'Altera, "pela web", a última coleta enviada. Depois edite essa '
                'coleta no app e sincronize para ver o conflito.'),
            onTap: () {
              final id = (api as PlataformaApiMock).simularEdicaoExterna();
              mostrarMensagem(
                  context,
                  id == null
                      ? 'Nenhuma coleta enviada ainda.'
                      : 'Pronto, a última coleta enviada foi alterada na plataforma.');
            },
          ),
        ],
        const Titulo('Conta'),
        ListTile(
          leading: const Icon(Icons.logout, color: Tema.erro),
          title: const Text('Sair'),
          onTap: _sair,
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Monitora Campo 1.0.0',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey)),
        ),
      ],
    );
  }
}
