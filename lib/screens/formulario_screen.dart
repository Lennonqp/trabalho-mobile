import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../core/formatos.dart';
import '../core/fotos.dart';
import '../core/tema.dart';
import '../data/local/banco_local.dart';
import '../data/repositorio.dart';
import '../models/formulario.dart';
import '../models/projeto.dart';
import '../services/auth_service.dart';
import '../services/conectividade_service.dart';
import '../services/localizacao_service.dart';
import '../services/sync_service.dart';
import '../widgets/campo_dinamico.dart';
import '../widgets/comuns.dart';

class EscolherFormularioScreen extends StatelessWidget {
  const EscolherFormularioScreen({super.key, required this.projetoId, this.ponto});

  final String projetoId;
  final PontoColeta? ponto;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nova coleta: formulário')),
      body: Column(
        children: [
          const FaixaOffline(),
          Expanded(
            child: CarregarConsulta<List<FormularioCampo>>(
              carregar: context.read<Repositorio>().formularios,
              vazio: 'Nenhum formulário disponível para este projeto.',
              construir: (context, formularios) {
                final doProjeto = formularios
                    .where((f) =>
                        f.projetosIds.isEmpty || f.projetosIds.contains(projetoId))
                    .toList();
                if (doProjeto.isEmpty) {
                  return const Center(
                      child: Text('Nenhum formulário configurado para este projeto.'));
                }
                return ListView(
                  children: doProjeto
                      .map((f) => ListTile(
                            leading: const Icon(Icons.assignment_outlined),
                            title: Text(f.titulo),
                            subtitle: Text(f.descricao),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FormularioScreen(
                                  formulario: f,
                                  projetoId: projetoId,
                                  ponto: ponto,
                                ),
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

// Tela de preenchimento da coleta (AM-03 e AM-05)
class FormularioScreen extends StatefulWidget {
  const FormularioScreen({
    super.key,
    required this.formulario,
    required this.projetoId,
    this.ponto,
    this.registroExistente,
  });

  final FormularioCampo formulario;
  final String projetoId;
  final PontoColeta? ponto;

  final RegistroCampo? registroExistente;

  @override
  State<FormularioScreen> createState() => _FormularioScreenState();
}

class _FormularioScreenState extends State<FormularioScreen> {
  final _form = GlobalKey<FormState>();
  final _respostas = <String, dynamic>{};
  final _fotos = <FotoCampo>[];

  double? _lat;
  double? _lng;
  double? _precisao;
  bool _buscandoGps = false;
  String? _problemaGps;
  bool _gpsPrecisaConfiguracao = false;

  PontoColeta? _ponto;
  List<PontoColeta> _pontosDoProjeto = [];

  bool _alterado = false;
  bool _salvando = false;

  FormularioCampo get _f => widget.formulario;
  bool get _editando => widget.registroExistente != null;

  @override
  void initState() {
    super.initState();
    _ponto = widget.ponto;

    final existente = widget.registroExistente;
    if (existente != null) {
      _respostas.addAll(existente.respostas);
      _fotos.addAll(existente.fotos);
      _lat = existente.latitude;
      _lng = existente.longitude;
      _precisao = existente.precisaoMetros;
    } else if (_f.exigeGps) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _capturarGps());
    }

    context.read<Repositorio>().pontos(widget.projetoId).then((c) {
      if (!mounted) return;
      setState(() {
        _pontosDoProjeto = c.dados;
        if (existente?.pontoColetaId != null) {
          _ponto = c.dados
              .where((pt) => pt.id == existente!.pontoColetaId)
              .firstOrNull;
        }
      });
    }).catchError((_) {});
  }

  Future<void> _capturarGps() async {
    setState(() {
      _buscandoGps = true;
      _problemaGps = null;
    });
    final resultado = await context.read<LocalizacaoService>().posicaoAtual();
    if (!mounted) return;
    setState(() {
      _buscandoGps = false;
      if (resultado.sucesso) {
        _lat = resultado.posicao!.latitude;
        _lng = resultado.posicao!.longitude;
        _precisao = resultado.posicao!.accuracy;
        _alterado = true;
      } else {
        _problemaGps = resultado.problema;
        _gpsPrecisaConfiguracao = resultado.precisaAbrirConfiguracoes;
      }
    });
  }

  double? get _distanciaDoPonto {
    if (_ponto == null || _lat == null || _lng == null) return null;
    return Geolocator.distanceBetween(
        _lat!, _lng!, _ponto!.latitude, _ponto!.longitude);
  }

  // Tira a foto, copia para a pasta do app e salva a coordenada junto
  Future<void> _tirarFoto() async {
    final localizacao = context.read<LocalizacaoService>();

    if (await localizacao.cameraBloqueada()) {
      if (!mounted) return;
      final abrir = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Câmera bloqueada'),
          content: const Text(
              'O acesso à câmera foi negado. Para tirar fotos, libere a permissão nas configurações do app.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Agora não')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Abrir configurações')),
          ],
        ),
      );
      if (abrir == true) await localizacao.abrirConfiguracoesApp();
      return;
    }

    XFile? imagem;
    try {
      imagem = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: kIsWeb ? 50 : 70,
        maxWidth: kIsWeb ? 1280 : 1920,
      );
    } catch (e) {
      if (mounted) {
        mostrarMensagem(context, 'Não foi possível abrir a câmera.', erro: true);
      }
      return;
    }
    if (imagem == null) return;

    final String destino;
    if (kIsWeb) {
      // no navegador não tem pasta, então guarda a foto como texto
      destino = 'data:image/jpeg;base64,${base64Encode(await imagem.readAsBytes())}';
    } else {
      final pasta = await BancoLocal.pastaFotos();
      destino = p.join(pasta.path, '${const Uuid().v4()}.jpg');
      await File(imagem.path).copy(destino);
    }

    double? lat = _lat, lng = _lng;
    final pos = await localizacao.posicaoAtual();
    if (pos.sucesso) {
      lat = pos.posicao!.latitude;
      lng = pos.posicao!.longitude;
    }

    if (!mounted) return;
    setState(() {
      _fotos.add(FotoCampo(
        caminhoLocal: destino,
        latitude: lat,
        longitude: lng,
        tiradaEm: DateTime.now(),
      ));
      _alterado = true;
    });
  }

  Future<void> _removerFoto(FotoCampo foto) async {
    setState(() {
      _fotos.remove(foto);
      _alterado = true;
    });
    if (foto.enviada || kIsWeb) return;
    try {
      await File(foto.caminhoLocal).delete();
    } catch (_) {
    }
  }

  // Salva sempre no celular primeiro, depois o SyncService envia
  Future<void> _salvar() async {
    final valido = _form.currentState!.validate();
    if (!valido) {
      mostrarMensagem(context, 'Confira os campos obrigatórios destacados.',
          erro: true);
      return;
    }
    if (_f.exigeGps && (_lat == null || _lng == null)) {
      mostrarMensagem(context, 'Esse formulário precisa da coordenada GPS.',
          erro: true);
      return;
    }
    if (_fotos.length < _f.minimoFotos) {
      mostrarMensagem(
          context, 'Tire pelo menos ${_f.minimoFotos} foto(s) para salvar.',
          erro: true);
      return;
    }
    if (_f.id == 'analise_agua' && _ponto == null) {
      mostrarMensagem(context, 'Escolha o ponto de coleta da análise.',
          erro: true);
      return;
    }

    setState(() => _salvando = true);
    final usuario = context.read<AuthService>().usuario!;
    final sync = context.read<SyncService>();
    final online = context.read<ConectividadeService>().online;
    final existente = widget.registroExistente;

    final registro = RegistroCampo(
      idLocal: existente?.idLocal ?? const Uuid().v4(),
      formularioId: _f.id,
      formularioTitulo: _f.titulo,
      projetoId: widget.projetoId,
      pontoColetaId: _ponto?.id,
      respostas: Map.of(_respostas),
      latitude: _lat,
      longitude: _lng,
      precisaoMetros: _precisao,
      fotos: List.of(_fotos),
      criadoEm: existente?.criadoEm ?? DateTime.now(),
      autorId: existente?.autorId ?? usuario.id,
      autorNome: existente?.autorNome ?? usuario.nome,
      idServidor: existente?.idServidor,
      versao: existente?.versao ?? 0,
      sincronizadoEm: existente?.sincronizadoEm,
    );

    await sync.enfileirar(registro);
    if (!mounted) return;

    mostrarMensagem(
      context,
      online
          ? 'Coleta salva. Enviando para a plataforma...'
          : 'Coleta salva no aparelho. Ela será enviada quando a internet voltar.',
    );
    Navigator.pop(context, true);
  }

  Future<bool> _confirmarSaida() async {
    final sair = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Descartar preenchimento?'),
        content: const Text('O que você preencheu ainda não foi salvo.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Continuar preenchendo')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Descartar')),
        ],
      ),
    );
    return sair ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_alterado || _salvando,
      onPopInvokedWithResult: (saiu, _) async {
        if (saiu) return;
        final navegador = Navigator.of(context);
        if (await _confirmarSaida()) navegador.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_editando ? 'Editar coleta' : _f.titulo),
        ),
        body: Column(
          children: [
            const FaixaOffline(),
            Expanded(
              child: Form(
                key: _form,
                onChanged: () => _alterado = true,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 100),
                  children: [
                    if (_f.descricao.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Text(_f.descricao,
                            style: const TextStyle(color: Colors.grey)),
                      ),
                    _seletorPonto(),
                    _cartaoGps(),
                    const Titulo('Informações'),
                    ..._f.campos.map((c) => CampoDinamico(
                          campo: c,
                          valor: _respostas[c.chave],
                          aoMudar: (v) => setState(() {
                            _respostas[c.chave] = v;
                            _alterado = true;
                          }),
                        )),
                    _secaoFotos(),
                  ],
                ),
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _salvando ? null : _salvar,
          icon: _salvando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.save),
          label: const Text('Salvar coleta'),
        ),
      ),
    );
  }

  Widget _seletorPonto() {
    if (widget.ponto != null) {
      return ListTile(
        leading: const Icon(Icons.place, color: Tema.azulAgua),
        title: Text('Ponto ${widget.ponto!.codigo}'),
        subtitle: Text(widget.ponto!.descricao),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: DropdownButtonFormField<String?>(
        value: _ponto?.id,
        decoration: const InputDecoration(
          labelText: 'Ponto de coleta (opcional)',
          prefixIcon: Icon(Icons.place_outlined),
        ),
        items: [
          const DropdownMenuItem<String?>(value: null, child: Text('Sem ponto vinculado')),
          ..._pontosDoProjeto.map((pt) => DropdownMenuItem<String?>(
                value: pt.id,
                child: Text('${pt.codigo} — ${pt.descricao}',
                    overflow: TextOverflow.ellipsis),
              )),
        ],
        onChanged: (id) => setState(() {
          _ponto = _pontosDoProjeto.where((pt) => pt.id == id).firstOrNull;
          _alterado = true;
        }),
      ),
    );
  }

  Widget _cartaoGps() {
    final distancia = _distanciaDoPonto;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.gps_fixed,
                    color: _lat != null ? Tema.verde : Colors.grey),
                const SizedBox(width: 8),
                Text(_f.exigeGps ? 'Localização *' : 'Localização',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const Spacer(),
                if (_buscandoGps)
                  const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                else
                  TextButton.icon(
                    onPressed: _capturarGps,
                    icon: const Icon(Icons.my_location, size: 18),
                    label: Text(_lat == null ? 'Capturar' : 'Atualizar'),
                  ),
              ],
            ),
            if (_lat != null) ...[
              Text(formatarCoordenada(_lat, _lng)),
              if (_precisao != null)
                Text('Precisão aproximada: ${_precisao!.toStringAsFixed(0)} m',
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ] else if (_buscandoGps)
              const Text('Buscando sinal do GPS... em área aberta é mais rápido.',
                  style: TextStyle(fontSize: 12))
            else if (_problemaGps == null)
              const Text('Ainda sem coordenada.', style: TextStyle(fontSize: 12)),
            if (_problemaGps != null) ...[
              const SizedBox(height: 4),
              Text(_problemaGps!, style: const TextStyle(color: Tema.erro)),
              if (_gpsPrecisaConfiguracao)
                TextButton(
                  onPressed: () {
                    final loc = context.read<LocalizacaoService>();
                    _problemaGps!.contains('desligado')
                        ? loc.abrirConfiguracoesGps()
                        : loc.abrirConfiguracoesApp();
                  },
                  child: const Text('Abrir configurações'),
                ),
            ],
            if (distancia != null && distancia > 200)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Atenção: você está a ${distancia.toStringAsFixed(0)} m do ponto ${_ponto!.codigo}.',
                  style: const TextStyle(color: Tema.alerta, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _secaoFotos() {
    final titulo = _f.minimoFotos > 0
        ? 'Fotos (mínimo ${_f.minimoFotos})'
        : 'Fotos';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Titulo(titulo),
        SizedBox(
          height: 110,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              ..._fotos.map((foto) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Stack(
                      children: [
                        MiniaturaFoto(foto.caminhoLocal, enviada: foto.enviada),
                        if (foto.latitude != null)
                          const Positioned(
                            left: 4,
                            bottom: 4,
                            child: Icon(Icons.location_on,
                                size: 16, color: Colors.white),
                          ),
                        if (!foto.enviada)
                          Positioned(
                            right: 0,
                            top: 0,
                            child: IconButton(
                              visualDensity: VisualDensity.compact,
                              style: IconButton.styleFrom(
                                  backgroundColor: Colors.black54),
                              icon: const Icon(Icons.close,
                                  size: 16, color: Colors.white),
                              onPressed: () => _removerFoto(foto),
                            ),
                          ),
                      ],
                    ),
                  )),
              InkWell(
                onTap: _tirarFoto,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo),
                      SizedBox(height: 4),
                      Text('Tirar foto', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
