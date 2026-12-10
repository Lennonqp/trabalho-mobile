// Configurações do app. O backend REST é o padrão; use USAR_MOCK=true apenas
// para demonstrações isoladas sem servidor.
class Env {
  static const bool usarMock =
      bool.fromEnvironment('USAR_MOCK', defaultValue: false);

  static const String apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:8000/v1',
  );

  static const Duration timeout = Duration(seconds: 20);

  static const Duration intervaloSincronizacao = Duration(minutes: 5);
}
