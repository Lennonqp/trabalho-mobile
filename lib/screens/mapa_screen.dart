import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../core/formatos.dart';
import '../core/tema.dart';
import '../data/repositorio.dart';
import '../models/projeto.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/localizacao_service.dart';
import '../widgets/comuns.dart';
import 'ponto_screen.dart';
import 'propriedade_screen.dart';

// Mapa com propriedades, áreas, pontos e camadas (AM-06)
class MapaScreen extends StatefulWidget {
  const MapaScreen({super.key});

  @override
  State<MapaScreen> createState() => _MapaScreenState();
}

class _DadosMapa {
  List<Propriedade> propriedades = [];
  List<Area> areas = [];
  List<PontoColeta> pontos = [];
  List<CamadaMapa> camadas = [];
  bool doCache = false;
}

class _MapaScreenState extends State<MapaScreen> {
  final _mapa = MapController();

  List<Projeto> _projetos = [];
  Projeto? _projeto;
  _DadosMapa? _dados;
  bool _carregando = true;
  Object? _erro;
  LatLng? _minhaPosicao;

  bool _verPropriedades = true;
  bool _verAreas = true;
  bool _verPontos = true;
  final Set<String> _camadasLigadas = {};

  @override
  void initState() {
    super.initState();
    _carregarProjetos();
  }

  Future<void> _carregarProjetos() async {
    try {
      final c = await context.read<Repositorio>().projetos();
      if (!mounted) return;
      setState(() => _projetos = c.dados);
      if (c.dados.isNotEmpty) await _escolherProjeto(c.dados.first);
      if (c.dados.isEmpty) setState(() => _carregando = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e;
          _carregando = false;
        });
      }
    }
  }

  Future<void> _escolherProjeto(Projeto p) async {
    setState(() {
      _projeto = p;
      _carregando = true;
      _erro = null;
    });
    final repo = context.read<Repositorio>();
    final usuario = context.read<AuthService>().usuario!;
    final dados = _DadosMapa();

    try {
      final props = await repo.propriedades(p.id);
      final pontos = await repo.pontos(p.id);
      final camadas = await repo.camadas(p.id);
      dados
        ..propriedades = props.dados
        ..pontos = pontos.dados
        ..camadas = camadas.dados.where((c) => usuario.podeAcessar(c.nivel)).toList()
        ..doCache = props.doCache || pontos.doCache;

      for (final pr in props.dados) {
        try {
          dados.areas.addAll((await repo.areas(pr.id)).dados);
        } catch (_) {
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e;
          _carregando = false;
        });
      }
      return;
    }

    if (!mounted) return;
    setState(() {
      _dados = dados;
      _carregando = false;
      _camadasLigadas
        ..clear()
        ..addAll(dados.camadas.map((c) => c.id));
    });
    _enquadrar();
  }

  void _enquadrar() {
    final d = _dados;
    if (d == null) return;
    final pontos = <LatLng>[
      ...d.pontos.map((p) => LatLng(p.latitude, p.longitude)),
      ...d.propriedades
          .where((p) => p.latitude != null && p.longitude != null)
          .map((p) => LatLng(p.latitude!, p.longitude!)),
    ];
    if (pontos.isEmpty) return;
    if (pontos.length == 1) {
      _mapa.move(pontos.first, 15);
      return;
    }
    _mapa.fitCamera(CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(pontos),
      padding: const EdgeInsets.all(48),
    ));
  }

  Future<void> _irParaMinhaPosicao() async {
    final r = await context.read<LocalizacaoService>().posicaoAtual();
    if (!mounted) return;
    if (!r.sucesso) {
      mostrarMensagem(context, r.problema!, erro: true);
      return;
    }
    final pos = LatLng(r.posicao!.latitude, r.posicao!.longitude);
    setState(() => _minhaPosicao = pos);
    _mapa.move(pos, 16);
  }

  void _mostrarPonto(PontoColeta pt) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(pt.tipo == 'agua' ? Icons.water_drop : Icons.park,
                  color: pt.tipo == 'agua' ? Tema.azulAgua : Tema.verde),
              title: Text('Ponto ${pt.codigo}'),
              subtitle: Text(
                  '${pt.descricao}\n${formatarCoordenada(pt.latitude, pt.longitude)}'),
              isThreeLine: true,
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => PontoScreen(ponto: pt)),
                  );
                },
                child: const Text('Abrir ponto'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _mostrarPropriedade(Propriedade p) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.home_work_outlined),
              title: Text(p.nome),
              subtitle: Text(
                  '${p.proprietario} • ${p.areaHectares?.toStringAsFixed(1) ?? '-'} ha'),
              trailing:
                  p.nivel == NivelAcesso.sigiloso ? const SeloSigiloso() : null,
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => PropriedadeScreen(propriedade: p)),
                  );
                },
                child: const Text('Abrir propriedade'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _abrirCamadas() {
    final d = _dados;
    showModalBottomSheet(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, atualizar) {
          void mudar(VoidCallback f) {
            setState(f);
            atualizar(() {});
          }

          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                const Titulo('Camadas do mapa'),
                SwitchListTile(
                  title: const Text('Propriedades'),
                  value: _verPropriedades,
                  onChanged: (v) => mudar(() => _verPropriedades = v),
                ),
                SwitchListTile(
                  title: const Text('Áreas'),
                  value: _verAreas,
                  onChanged: (v) => mudar(() => _verAreas = v),
                ),
                SwitchListTile(
                  title: const Text('Pontos de coleta'),
                  value: _verPontos,
                  onChanged: (v) => mudar(() => _verPontos = v),
                ),
                if (d != null && d.camadas.isNotEmpty)
                  const Titulo('Croquis e camadas da plataforma'),
                ...?d?.camadas.map((c) => SwitchListTile(
                      title: Text(c.nome),
                      subtitle: c.nivel == NivelAcesso.sigiloso
                          ? const Align(
                              alignment: Alignment.centerLeft,
                              child: SeloSigiloso())
                          : null,
                      value: _camadasLigadas.contains(c.id),
                      onChanged: (v) => mudar(() => v
                          ? _camadasLigadas.add(c.id)
                          : _camadasLigadas.remove(c.id)),
                    )),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _dados;
    final camadasVisiveis =
        d?.camadas.where((c) => _camadasLigadas.contains(c.id)).toList() ?? [];

    return Column(
      children: [
        if (_projetos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: DropdownButtonFormField<String>(
              value: _projeto?.id,
              decoration: const InputDecoration(labelText: 'Projeto'),
              items: _projetos
                  .map((p) => DropdownMenuItem(value: p.id, child: Text(p.nome)))
                  .toList(),
              onChanged: (id) =>
                  _escolherProjeto(_projetos.firstWhere((p) => p.id == id)),
            ),
          ),
        if (d?.doCache == true)
          Container(
            width: double.infinity,
            color: Colors.amber.shade100,
            padding: const EdgeInsets.all(4),
            child: const Text(
              'Sem internet: mostrando os dados salvos. O fundo do mapa pode não carregar.',
              style: TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapa,
                options: const MapOptions(
                  initialCenter: LatLng(-22.35, -47.58),
                  initialZoom: 11,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'br.com.monitoracampo.app',
                  ),
                  OverlayImageLayer(
                    overlayImages: camadasVisiveis
                        .where((c) =>
                            c.tipo == 'imagem' &&
                            c.urlImagem != null &&
                            c.cantoNoroeste != null &&
                            c.cantoSudeste != null)
                        .map((c) => OverlayImage(
                              bounds: LatLngBounds(
                                LatLng(c.cantoNoroeste![0], c.cantoNoroeste![1]),
                                LatLng(c.cantoSudeste![0], c.cantoSudeste![1]),
                              ),
                              opacity: 0.7,
                              imageProvider: NetworkImage(c.urlImagem!),
                            ))
                        .toList(),
                  ),
                  PolygonLayer(
                    polygons: [
                      for (final c in camadasVisiveis.where((c) => c.tipo == 'poligonos'))
                        for (final pol in c.poligonos.where((p) => p.length >= 3))
                          Polygon(
                            points: pol.map((p) => LatLng(p[0], p[1])).toList(),
                            color: Colors.purple.withValues(alpha: 0.08),
                            borderColor: Colors.purple,
                            borderStrokeWidth: 2,
                          ),
                      if (_verAreas && d != null)
                        for (final a in d.areas.where((a) => a.contorno.length >= 3))
                          Polygon(
                            points: a.contorno.map((p) => LatLng(p[0], p[1])).toList(),
                            color: Tema.verde.withValues(alpha: 0.35),
                            borderColor: Tema.verde,
                            borderStrokeWidth: 2,
                          ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      if (_verPropriedades && d != null)
                        for (final p in d.propriedades.where(
                            (p) => p.latitude != null && p.longitude != null))
                          Marker(
                            point: LatLng(p.latitude!, p.longitude!),
                            width: 36,
                            height: 36,
                            child: GestureDetector(
                              onTap: () => _mostrarPropriedade(p),
                              child: const Icon(Icons.home_work,
                                  color: Colors.brown, size: 32),
                            ),
                          ),
                      if (_verPontos && d != null)
                        for (final pt in d.pontos)
                          Marker(
                            point: LatLng(pt.latitude, pt.longitude),
                            width: 36,
                            height: 36,
                            child: GestureDetector(
                              onTap: () => _mostrarPonto(pt),
                              child: Icon(Icons.location_on,
                                  color: pt.tipo == 'agua'
                                      ? Tema.azulAgua
                                      : Tema.verde,
                                  size: 36),
                            ),
                          ),
                      if (_minhaPosicao != null)
                        Marker(
                          point: _minhaPosicao!,
                          width: 24,
                          height: 24,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.blue,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const RichAttributionWidget(
                    attributions: [TextSourceAttribution('OpenStreetMap')],
                  ),
                ],
              ),
              if (_carregando) const Center(child: CircularProgressIndicator()),
              if (_erro != null)
                Container(
                  color: Colors.white70,
                  child: MensagemErro(erro: _erro!, aoTentarDeNovo: _carregarProjetos),
                ),
              Positioned(
                right: 12,
                top: 12,
                child: Column(
                  children: [
                    FloatingActionButton.small(
                      heroTag: 'camadas',
                      onPressed: _abrirCamadas,
                      tooltip: 'Camadas',
                      child: const Icon(Icons.layers),
                    ),
                    const SizedBox(height: 8),
                    FloatingActionButton.small(
                      heroTag: 'enquadrar',
                      onPressed: _enquadrar,
                      tooltip: 'Ver projeto inteiro',
                      child: const Icon(Icons.zoom_out_map),
                    ),
                    const SizedBox(height: 8),
                    FloatingActionButton.small(
                      heroTag: 'minha_posicao',
                      onPressed: _irParaMinhaPosicao,
                      tooltip: 'Minha posição',
                      child: const Icon(Icons.my_location),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
