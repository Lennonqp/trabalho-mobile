import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/formulario.dart';
import 'armazenamento_seguro.dart';
import 'banco_sqlite.dart';
import 'banco_web.dart';

// No celular usa o SQLite criptografado. No Chrome (só para testar) usa o
// armazenamento do navegador, porque o SQLCipher não funciona na web.
abstract class BancoLocal {
  factory BancoLocal(ArmazenamentoSeguro seguro) =>
      kIsWeb ? BancoWeb() : BancoSqlite(seguro);

  Future<void> salvarRegistro(RegistroCampo r);

  Future<RegistroCampo?> buscarRegistro(String idLocal);

  Future<List<RegistroCampo>> listarRegistros({
    List<StatusSync>? status,
    String? pontoColetaId,
  });

  Future<Map<StatusSync, int>> contarPorStatus();

  Future<void> destravarEnviosInterrompidos();

  Future<void> excluirRegistro(RegistroCampo r);

  Future<void> salvarCache(String chave, dynamic conteudo);

  Future<({dynamic conteudo, DateTime atualizadoEm})?> lerCache(String chave);

  Future<void> limparTudo();

  // pasta privada do app onde as fotos ficam até serem enviadas (só no celular)
  static Future<Directory> pastaFotos() async {
    final base = await getApplicationDocumentsDirectory();
    final pasta = Directory(p.join(base.path, 'fotos'));
    if (!await pasta.exists()) await pasta.create(recursive: true);
    return pasta;
  }
}
