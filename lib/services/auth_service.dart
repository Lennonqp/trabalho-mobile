import 'package:flutter/foundation.dart';

import '../data/api/plataforma_api.dart';
import '../data/local/armazenamento_seguro.dart';
import '../data/local/banco_local.dart';
import '../models/usuario.dart';

class AuthService extends ChangeNotifier {
  AuthService(this._api, this._seguro, this._banco);

  final PlataformaApi _api;
  final ArmazenamentoSeguro _seguro;
  final BancoLocal _banco;

  Usuario? _usuario;
  bool _carregando = true;

  Usuario? get usuario => _usuario;
  bool get logado => _usuario != null;
  bool get carregando => _carregando;

  // Recupera o login salvo, assim dá para abrir o app sem internet
  Future<void> restaurarSessao() async {
    final token = await _seguro.lerToken();
    final dados = await _seguro.lerUsuario();
    if (token != null && dados != null) {
      _api.token = token;
      _usuario = Usuario.fromJson(dados);
    }
    _carregando = false;
    notifyListeners();
  }

  Future<void> entrar(String email, String senha) async {
    final resp = await _api.login(email, senha);
    final token = resp['token'] as String;
    final usuario = Usuario.fromJson(Map<String, dynamic>.from(resp['usuario']));

    // se for outro usuário no mesmo celular, apaga os dados do anterior
    final anterior = await _seguro.lerUsuario();
    if (anterior != null && anterior['id'] != usuario.id) {
      await _banco.limparTudo();
    }

    _api.token = token;
    await _seguro.salvarSessao(token, usuario.toJson());
    _usuario = usuario;
    notifyListeners();
  }

  Future<void> sair({bool apagarDadosLocais = true}) async {
    if (apagarDadosLocais) await _banco.limparTudo();
    await _seguro.limparSessao();
    _api.token = null;
    _usuario = null;
    notifyListeners();
  }
}
