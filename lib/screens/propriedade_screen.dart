import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../core/formatos.dart';
import '../core/tema.dart';
import '../data/repositorio.dart';
import '../models/projeto.dart';
import '../models/usuario.dart';
import '../widgets/comuns.dart';
import 'projeto_screen.dart';

typedef _DadosPropriedade = ({List<Area> areas, List<PontoColeta> pontos});

class PropriedadeScreen extends StatelessWidget {
  const PropriedadeScreen({super.key, required this.propriedade});

  final Propriedade propriedade;

  Future<Consulta<_DadosPropriedade>> _carregar(
      Repositorio repo) async {
    final areas = await repo.areas(propriedade.id);
    final pontos = await repo.pontos(propriedade.projetoId);
    return Consulta(
      (
        areas: areas.dados,
        pontos: pontos.dados
            .where((p) => p.propriedadeId == propriedade.id)
            .toList(),
      ),
      doCache: areas.doCache || pontos.doCache,
      atualizadoEm: areas.atualizadoEm,
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repositorio>();
    final p = propriedade;

    return Scaffold(
      appBar: AppBar(title: Text(p.nome)),
      body: Column(
        children: [
          const FaixaOffline(),
          Expanded(
            child: CarregarConsulta<_DadosPropriedade>(
              carregar: () => _carregar(repo),
              construir: (context, dados) => ListView(
                children: [
                  if (p.latitude != null && p.longitude != null)
                    SizedBox(
                      height: 220,
                      child: _MiniMapa(
                        centro: LatLng(p.latitude!, p.longitude!),
                        areas: dados.areas,
                        pontos: dados.pontos,
                      ),
                    ),
                  ListTile(
                    title: const Text('Proprietário'),
                    subtitle: Text(p.proprietario),
                    trailing: p.nivel == NivelAcesso.sigiloso
                        ? const SeloSigiloso()
                        : null,
                  ),
                  ListTile(
                    title: const Text('Área total'),
                    subtitle: Text(
                        '${p.areaHectares?.toStringAsFixed(1) ?? '-'} hectares'),
                  ),
                  ListTile(
                    title: const Text('Coordenada da sede'),
                    subtitle: Text(formatarCoordenada(p.latitude, p.longitude)),
                  ),
                  const Titulo('Áreas'),
                  if (dados.areas.isEmpty)
                    const ListTile(title: Text('Nenhuma área cadastrada.')),
                  ...dados.areas.map((a) => ListTile(
                        leading: const Icon(Icons.crop_square, color: Tema.verde),
                        title: Text(a.nome),
                        subtitle: Text(a.tipo),
                      )),
                  const Titulo('Pontos de coleta'),
                  if (dados.pontos.isEmpty)
                    const ListTile(title: Text('Nenhum ponto nesta propriedade.')),
                  ...dados.pontos.map((pt) => ItemPonto(pt)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMapa extends StatelessWidget {
  const _MiniMapa({
    required this.centro,
    required this.areas,
    required this.pontos,
  });

  final LatLng centro;
  final List<Area> areas;
  final List<PontoColeta> pontos;

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      options: MapOptions(initialCenter: centro, initialZoom: 15),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'br.com.monitoracampo.app',
        ),
        PolygonLayer(
          polygons: areas
              .where((a) => a.contorno.length >= 3)
              .map((a) => Polygon(
                    points: a.contorno.map((c) => LatLng(c[0], c[1])).toList(),
                    color: Tema.verde.withValues(alpha: 0.3),
                    borderColor: Tema.verde,
                    borderStrokeWidth: 2,
                  ))
              .toList(),
        ),
        MarkerLayer(
          markers: pontos
              .map((pt) => Marker(
                    point: LatLng(pt.latitude, pt.longitude),
                    width: 30,
                    height: 30,
                    child: Icon(Icons.location_on,
                        color: pt.tipo == 'agua' ? Tema.azulAgua : Tema.verde,
                        size: 30),
                  ))
              .toList(),
        ),
      ],
    );
  }
}
