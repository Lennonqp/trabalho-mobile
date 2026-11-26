import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/repositorio.dart';
import '../models/projeto.dart';
import '../services/auth_service.dart';
import '../widgets/comuns.dart';
import 'formulario_screen.dart';

class NovaColetaScreen extends StatelessWidget {
  const NovaColetaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final usuario = context.read<AuthService>().usuario!;
    return Scaffold(
      appBar: AppBar(title: const Text('Nova coleta: projeto')),
      body: Column(
        children: [
          const FaixaOffline(),
          Expanded(
            child: CarregarConsulta<List<Projeto>>(
              carregar: context.read<Repositorio>().projetos,
              vazio: 'Nenhum projeto disponível. Abra o app com internet ao menos uma vez.',
              construir: (context, projetos) {
                final meus =
                    projetos.where((p) => usuario.participaDoProjeto(p.id));
                return ListView(
                  children: meus
                      .map((p) => ListTile(
                            leading: CircleAvatar(child: Text(p.tipo.rotulo[0])),
                            title: Text(p.nome),
                            subtitle: Text(p.municipio),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    EscolherFormularioScreen(projetoId: p.id),
                              ),
                            ),
                          ))
                      .toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
