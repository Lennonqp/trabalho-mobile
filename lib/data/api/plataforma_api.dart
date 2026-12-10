// Contrato comum para a API REST e para o modo demonstrativo opcional.
abstract class PlataformaApi {
  Future<Map<String, dynamic>> login(String email, String senha);

  set token(String? valor);

  Future<dynamic> get(String caminho);

  Future<Map<String, dynamic>> post(String caminho, Map<String, dynamic> corpo);

  Future<String> enviarArquivo(List<int> bytes, String idCliente);

  Future<List<int>> baixarArquivo(String url);
}
