import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

// No celular a foto é um arquivo. No Chrome não tem pasta, então a foto fica
// guardada como texto (data:image/jpeg;base64,...).

Future<List<int>> lerBytesFoto(String caminho) async {
  if (caminho.startsWith('data:')) {
    return UriData.parse(caminho).contentAsBytes();
  }
  return XFile(caminho).readAsBytes();
}

class MiniaturaFoto extends StatelessWidget {
  const MiniaturaFoto(this.caminho, {super.key, this.tamanho = 100, this.enviada = false});

  final String caminho;
  final double tamanho;
  final bool enviada;

  @override
  Widget build(BuildContext context) {
    Widget erro(BuildContext _, Object __, StackTrace? ___) => Container(
          width: tamanho,
          height: tamanho,
          color: Colors.grey.shade300,
          child: Icon(enviada ? Icons.cloud_done : Icons.broken_image),
        );

    final Widget imagem;
    if (caminho.startsWith('data:')) {
      imagem = Image.memory(UriData.parse(caminho).contentAsBytes(),
          width: tamanho, height: tamanho, fit: BoxFit.cover, errorBuilder: erro);
    } else if (kIsWeb) {
      imagem = Image.network(caminho,
          width: tamanho, height: tamanho, fit: BoxFit.cover, errorBuilder: erro);
    } else {
      imagem = Image.file(File(caminho),
          width: tamanho, height: tamanho, fit: BoxFit.cover, errorBuilder: erro);
    }
    return ClipRRect(borderRadius: BorderRadius.circular(8), child: imagem);
  }
}
