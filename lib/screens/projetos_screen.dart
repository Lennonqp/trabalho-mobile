import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatos.dart';
import '../core/tema.dart';
import '../data/repositorio.dart';
import '../models/projeto.dart';
import '../models/usuario.dart';
import '../widgets/comuns.dart';
import 'projeto_screen.dart';

class ProjetosScreen extends StatefulWidget {
  const ProjetosScreen({super.key});

  @override
  State<ProjetosScreen> createState() => _ProjetosScreenState();
}

class _ProjetosScreenState extends State<ProjetosScreen> {
  TipoProjeto? _filtro;
  String _busca = '';

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repositorio>();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Buscar projeto ou município',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _busca = v.toLowerCase()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Todos'),
                selected: _filtro == null,
                onSelected: (_) => setState(() => _filtro = null),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Muda'),
                selected: _filtro == TipoProjeto.muda,
                onSelected: (_) => setState(() => _filtro = TipoProjeto.muda),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('PSA'),
                selected: _filtro == TipoProjeto.psa,
                onSelected: (_) => setState(() => _filtro = TipoProjeto.psa),
              ),
            ],
          ),
        ),
        Expanded(
          child: CarregarConsulta<List<Projeto>>(
            carregar: repo.projetos,
            vazio: 'Você ainda não está vinculado a nenhum projeto.',
            construir: (context, projetos) {
              final lista = projetos
                  .where((p) => _filtro == null || p.tipo == _filtro)
                  .where((p) =>
                      _busca.isEmpty ||
                      p.nome.toLowerCase().contains(_busca) ||
                      p.municipio.toLowerCase().contains(_busca))
                  .toList();
              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 88),
                itemCount: lista.length,
                itemBuilder: (_, i) => _CartaoProjeto(lista[i]),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CartaoProjeto extends StatelessWidget {
  const _CartaoProjeto(this.projeto);
  final Projeto projeto;

  @override
  Widget build(BuildContext context) {
    final cor = projeto.tipo == TipoProjeto.muda ? Tema.verde : Tema.azulAgua;
    return Card(
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProjetoScreen(projetoId: projeto.id, nome: projeto.nome)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: cor, borderRadius: BorderRadius.circular(4)),
                    child: Text(projeto.tipo.rotulo,
                        style:
                            const TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                  if (projeto.nivel == NivelAcesso.sigiloso)
                    const SeloSigiloso(),
                  const Spacer(),
                  Text(projeto.municipio,
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
              const SizedBox(height: 8),
              Text(projeto.nome,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                '${formatarData(projeto.inicio)} até ${formatarData(projeto.fimPrevisto)}',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: projeto.progresso,
                color: cor,
                backgroundColor: cor.withValues(alpha: 0.15),
              ),
              const SizedBox(height: 4),
              Text(
                  '${(projeto.progresso * 100).round()}% das etapas concluídas',
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }
}
