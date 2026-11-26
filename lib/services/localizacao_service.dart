import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class ResultadoLocalizacao {
  final Position? posicao;
  final String? problema;
  final bool precisaAbrirConfiguracoes;

  const ResultadoLocalizacao.ok(this.posicao)
      : problema = null,
        precisaAbrirConfiguracoes = false;

  const ResultadoLocalizacao.falha(this.problema,
      {this.precisaAbrirConfiguracoes = false})
      : posicao = null;

  bool get sucesso => posicao != null;
}

// Pega a posição do GPS e trata as permissões
class LocalizacaoService {
  Future<ResultadoLocalizacao> posicaoAtual() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const ResultadoLocalizacao.falha(
        'O GPS do aparelho está desligado. Ative a localização para continuar.',
        precisaAbrirConfiguracoes: true,
      );
    }

    var permissao = await Geolocator.checkPermission();
    if (permissao == LocationPermission.denied) {
      permissao = await Geolocator.requestPermission();
    }
    if (permissao == LocationPermission.denied) {
      return const ResultadoLocalizacao.falha(
          'Sem permissão de localização não dá para registrar a coordenada.');
    }
    if (permissao == LocationPermission.deniedForever) {
      return const ResultadoLocalizacao.falha(
        'A permissão de localização foi negada. Libere nas configurações do app.',
        precisaAbrirConfiguracoes: true,
      );
    }

    try {
      final posicao = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 30),
        ),
      );
      return ResultadoLocalizacao.ok(posicao);
    } on TimeoutException {
      // se demorar demais, tenta usar a última posição conhecida
      // (no navegador isso não existe, por isso o try)
      try {
        final ultima = await Geolocator.getLastKnownPosition();
        if (ultima != null) return ResultadoLocalizacao.ok(ultima);
      } catch (_) {}
      return const ResultadoLocalizacao.falha(
          'Não foi possível obter o sinal do GPS. Tente em local mais aberto.');
    } catch (_) {
      return const ResultadoLocalizacao.falha(
          'Não foi possível pegar a localização. Verifique a permissão.');
    }
  }

  Future<bool> cameraBloqueada() async {
    try {
      return (await Permission.camera.status).isPermanentlyDenied;
    } catch (_) {
      return false;
    }
  }

  Future<void> abrirConfiguracoesApp() => openAppSettings();

  Future<void> abrirConfiguracoesGps() => Geolocator.openLocationSettings();
}
