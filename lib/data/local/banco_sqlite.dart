import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../../models/formulario.dart';
import 'armazenamento_seguro.dart';
import 'banco_local.dart';

// Banco do celular, criptografado (SQLCipher).
// Tabela registros = fila de coletas, tabela cache = dados para usar offline
class BancoSqlite implements BancoLocal {
  BancoSqlite(this._seguro);

  final ArmazenamentoSeguro _seguro;
  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final pasta = await getDatabasesPath();
    final senha = await _seguro.senhaDoBanco();

    _db = await openDatabase(
      p.join(pasta, 'monitora_campo.db'),
      password: senha,
      version: 1,
      onCreate: (db, versao) async {
        await db.execute('''
          CREATE TABLE registros (
            id_local TEXT PRIMARY KEY,
            formulario_id TEXT NOT NULL,
            formulario_titulo TEXT,
            projeto_id TEXT NOT NULL,
            ponto_coleta_id TEXT,
            respostas TEXT NOT NULL,
            latitude REAL,
            longitude REAL,
            precisao REAL,
            fotos TEXT,
            criado_em TEXT NOT NULL,
            autor_id TEXT,
            autor_nome TEXT,
            status TEXT NOT NULL,
            tentativas INTEGER DEFAULT 0,
            ultimo_erro TEXT,
            id_servidor TEXT,
            versao INTEGER DEFAULT 0,
            sincronizado_em TEXT,
            versao_servidor TEXT
          )
        ''');
        await db.execute(
            'CREATE INDEX idx_registros_status ON registros(status)');
        await db.execute('''
          CREATE TABLE cache (
            chave TEXT PRIMARY KEY,
            conteudo TEXT NOT NULL,
            atualizado_em TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  @override
  Future<void> salvarRegistro(RegistroCampo r) async {
    final banco = await db;
    await banco.insert('registros', r.paraBanco(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<RegistroCampo?> buscarRegistro(String idLocal) async {
    final banco = await db;
    final linhas = await banco
        .query('registros', where: 'id_local = ?', whereArgs: [idLocal]);
    return linhas.isEmpty ? null : RegistroCampo.doBanco(linhas.first);
  }

  @override
  Future<List<RegistroCampo>> listarRegistros({
    List<StatusSync>? status,
    String? pontoColetaId,
  }) async {
    final banco = await db;
    final filtros = <String>[];
    final args = <Object?>[];

    if (status != null && status.isNotEmpty) {
      filtros.add('status IN (${List.filled(status.length, '?').join(',')})');
      args.addAll(status.map((s) => s.name));
    }
    if (pontoColetaId != null) {
      filtros.add('ponto_coleta_id = ?');
      args.add(pontoColetaId);
    }

    final linhas = await banco.query(
      'registros',
      where: filtros.isEmpty ? null : filtros.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'criado_em DESC',
    );
    return linhas.map(RegistroCampo.doBanco).toList();
  }

  @override
  Future<Map<StatusSync, int>> contarPorStatus() async {
    final banco = await db;
    final linhas = await banco.rawQuery(
        'SELECT status, COUNT(*) AS total FROM registros GROUP BY status');
    return {
      for (final l in linhas)
        StatusSync.values.byName(l['status'] as String): l['total'] as int,
    };
  }

  // Se o app fechou no meio de um envio, volta o registro para a fila
  @override
  Future<void> destravarEnviosInterrompidos() async {
    final banco = await db;
    await banco.update('registros', {'status': StatusSync.pendente.name},
        where: 'status = ?', whereArgs: [StatusSync.enviando.name]);
  }

  @override
  Future<void> excluirRegistro(RegistroCampo r) async {
    for (final f in r.fotos) {
      if (f.caminhoLocal.startsWith('data:')) continue;
      final arquivo = File(f.caminhoLocal);
      if (await arquivo.exists()) await arquivo.delete();
    }
    final banco = await db;
    await banco
        .delete('registros', where: 'id_local = ?', whereArgs: [r.idLocal]);
  }

  @override
  Future<void> salvarCache(String chave, dynamic conteudo) async {
    final banco = await db;
    await banco.insert(
      'cache',
      {
        'chave': chave,
        'conteudo': jsonEncode(conteudo),
        'atualizado_em': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<({dynamic conteudo, DateTime atualizadoEm})?> lerCache(
      String chave) async {
    final banco = await db;
    final linhas =
        await banco.query('cache', where: 'chave = ?', whereArgs: [chave]);
    if (linhas.isEmpty) return null;
    return (
      conteudo: jsonDecode(linhas.first['conteudo'] as String),
      atualizadoEm: DateTime.parse(linhas.first['atualizado_em'] as String),
    );
  }

  @override
  Future<void> limparTudo() async {
    final banco = await db;
    final todos = await listarRegistros();
    for (final r in todos) {
      await excluirRegistro(r);
    }
    await banco.delete('cache');
  }
}
