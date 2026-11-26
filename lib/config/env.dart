// Configurações do app. Como não temos o backend ainda, deixei a API falsa (mock)
// ligada por padrão. Para usar a API de verdade é só passar USAR_MOCK=false.
class Env {
  static const bool usarMock =
      bool.fromEnvironment('USAR_MOCK', defaultValue: true);

  static const String apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://api.plataforma-ambiental.exemplo/v1',
  );

  static const Duration timeout = Duration(seconds: 20);

  static const Duration intervaloSincronizacao = Duration(minutes: 5);
}
