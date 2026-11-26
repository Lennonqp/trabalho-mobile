import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/erros.dart';
import '../core/formatos.dart';
import '../core/tema.dart';
import '../data/repositorio.dart';
import '../models/formulario.dart';
import '../services/conectividade_service.dart';

class FaixaOffline extends StatelessWidget {
  const FaixaOffline({super.key});

  @override
  Widget build(BuildContext context) {
    final online = context.watch<ConectividadeService>().online;
    if (online) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: Tema.alerta,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: const Row(
        children: [
          Icon(Icons.cloud_off, color: Colors.white, size: 18),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Sem internet. As coletas ficam salvas no aparelho e são enviadas depois.',
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class AvisoCache extends StatelessWidget {
  const AvisoCache(this.consulta, {super.key});

  final Consulta consulta;

  @override
  Widget build(BuildContext context) {
    if (!consulta.doCache) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: Colors.amber.shade100,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      child: Text(
        'Mostrando dados salvos em ${formatarDataHora(consulta.atualizadoEm)}',
        style: const TextStyle(fontSize: 12),
      ),
    );
  }
}

class CarregarConsulta<T> extends StatefulWidget {
  const CarregarConsulta({
    super.key,
    required this.carregar,
    required this.construir,
    this.vazio,
  });

  final Future<Consulta<T>> Function() carregar;
  final Widget Function(BuildContext context, T dados) construir;

  final String? vazio;

  @override
  State<CarregarConsulta<T>> createState() => _CarregarConsultaState<T>();
}

class _CarregarConsultaState<T> extends State<CarregarConsulta<T>> {
  late Future<Consulta<T>> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = widget.carregar();
  }

  Future<void> _recarregar() async {
    setState(() => _futuro = widget.carregar());
    try {
      await _futuro;
    } catch (_) {
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Consulta<T>>(
      future: _futuro,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return MensagemErro(erro: snap.error!, aoTentarDeNovo: _recarregar);
        }
        final consulta = snap.data!;
        final dados = consulta.dados;
        final listaVazia = dados is List && dados.isEmpty;

        return RefreshIndicator(
          onRefresh: _recarregar,
          child: Column(
            children: [
              AvisoCache(consulta),
              Expanded(
                child: listaVazia
                    ? ListView(children: [
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(widget.vazio ?? 'Nada por aqui ainda.',
                              textAlign: TextAlign.center),
                        ),
                      ])
                    : widget.construir(context, dados),
              ),
            ],
          ),
        );
      },
    );
  }
}

class MensagemErro extends StatelessWidget {
  const MensagemErro({super.key, required this.erro, this.aoTentarDeNovo});

  final Object erro;
  final VoidCallback? aoTentarDeNovo;

  @override
  Widget build(BuildContext context) {
    final semRede = erro is FalhaRede;
    final texto = erro is FalhaApp
        ? (erro as FalhaApp).mensagem
        : 'Algo deu errado: $erro';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(semRede ? Icons.cloud_off : Icons.error_outline,
                size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(texto, textAlign: TextAlign.center),
            if (semRede)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Essa informação ainda não foi baixada para uso offline.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            if (aoTentarDeNovo != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: aoTentarDeNovo,
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar de novo'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ChipStatus extends StatelessWidget {
  const ChipStatus(this.status, {super.key});

  final StatusSync status;

  @override
  Widget build(BuildContext context) {
    final (cor, icone) = switch (status) {
      StatusSync.sincronizado => (Tema.verde, Icons.cloud_done),
      StatusSync.pendente => (Colors.blueGrey, Icons.schedule),
      StatusSync.enviando => (Tema.azulAgua, Icons.cloud_upload),
      StatusSync.erro => (Tema.erro, Icons.error),
      StatusSync.conflito => (Tema.alerta, Icons.call_split),
      StatusSync.rascunho => (Colors.grey, Icons.edit_note),
    };
    return Chip(
      avatar: Icon(icone, size: 16, color: Colors.white),
      label: Text(status.rotulo,
          style: const TextStyle(color: Colors.white, fontSize: 12)),
      backgroundColor: cor,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      side: BorderSide.none,
    );
  }
}

class SeloSigiloso extends StatelessWidget {
  const SeloSigiloso({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        border: Border.all(color: Colors.red.shade200),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock, size: 12, color: Colors.red.shade700),
          const SizedBox(width: 3),
          Text('Sigiloso',
              style: TextStyle(fontSize: 11, color: Colors.red.shade700)),
        ],
      ),
    );
  }
}

class Titulo extends StatelessWidget {
  const Titulo(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Text(texto,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
      );
}

void mostrarMensagem(BuildContext context, String texto, {bool erro = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(texto),
      backgroundColor: erro ? Tema.erro : null,
    ));
}

String mensagemDoErro(Object e) =>
    e is FalhaApp ? e.mensagem : 'Algo deu errado: $e';
