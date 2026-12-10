import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../config/firebase_config.dart';
import '../models/formulario.dart';

// Backup das coletas na nuvem (Firebase / Firestore).
// Toda vez que uma coleta é sincronizada, o app manda uma cópia para a
// coleção "registros_backup". Se o Firebase estiver fora do ar ou der erro,
// a coleta continua salva normal no aparelho, o backup é só um extra.
class BackupFirebase {
  static bool _ligado = false;

  static bool get ligado => _ligado;

  static Future<void> iniciar() async {
    try {
      await Firebase.initializeApp(options: FirebaseConfig.opcoes);
      _ligado = true;
      debugPrint('[backup] Firebase ligado');
    } catch (e) {
      _ligado = false;
      debugPrint('[backup] Firebase desligado: $e');
    }
  }

  static Future<void> salvar(RegistroCampo registro) async {
    if (!_ligado) return;
    try {
      await FirebaseFirestore.instance
          .collection('registros_backup')
          .doc(registro.idLocal)
          .set({
        ...registro.paraApi(),
        'autor_nome': registro.autorNome,
        'formulario_titulo': registro.formularioTitulo,
        'backup_em': DateTime.now().toIso8601String(),
      });
      debugPrint('[backup] coleta ${registro.idLocal} copiada para o Firebase');
    } catch (e) {
      debugPrint('[backup] não consegui copiar a coleta: $e');
    }
  }
}
