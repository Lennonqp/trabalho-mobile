import 'package:flutter/foundation.dart';

// Configurações do app. O backend REST é o padrão; use USAR_MOCK=true apenas
// para demonstrações isoladas sem servidor.
class Env {
  static const bool usarMock =
      bool.fromEnvironment('USAR_MOCK', defaultValue: false);

  static const String _apiUrlInformada = String.fromEnvironment('API_URL');

  // Se não passar API_URL: no Chrome usa o próprio computador (localhost) e no
  // emulador do Android usa 10.0.2.2, que é o endereço do computador visto de dentro dele.
  // No celular de verdade, passe o IP do computador: --dart-define=API_URL=http://IP:8000/v1
  static String get apiUrl {
    if (_apiUrlInformada.isNotEmpty) return _apiUrlInformada;
    return kIsWeb ? 'http://localhost:8000/v1' : 'http://10.0.2.2:8000/v1';
  }

  static const Duration timeout = Duration(seconds: 20);

  static const Duration intervaloSincronizacao = Duration(minutes: 5);
}
