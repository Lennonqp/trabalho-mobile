import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

// Avisa quando a internet cai ou volta
class ConectividadeService extends ChangeNotifier {
  ConectividadeService() {
    _assinatura = Connectivity().onConnectivityChanged.listen(_atualizar);
    Connectivity().checkConnectivity().then(_atualizar);
  }

  late final StreamSubscription<List<ConnectivityResult>> _assinatura;
  bool _temRede = true;
  bool _modoOfflineSimulado = false;

  bool get online => _temRede && !_modoOfflineSimulado;

  bool get modoOfflineSimulado => _modoOfflineSimulado;

  // usado só para testar o modo offline sem desligar o wifi
  set modoOfflineSimulado(bool valor) {
    _modoOfflineSimulado = valor;
    notifyListeners();
  }

  void _atualizar(List<ConnectivityResult> resultado) {
    final antes = online;
    _temRede = resultado.any((r) => r != ConnectivityResult.none);
    if (antes != online) notifyListeners();
  }

  @override
  void dispose() {
    _assinatura.cancel();
    super.dispose();
  }
}
