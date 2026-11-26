import 'package:flutter/material.dart';

import '../core/formatos.dart';
import '../models/formulario.dart';

class CampoDinamico extends StatelessWidget {
  const CampoDinamico({
    super.key,
    required this.campo,
    required this.valor,
    required this.aoMudar,
    this.habilitado = true,
  });

  final CampoFormulario campo;
  final dynamic valor;
  final ValueChanged<dynamic> aoMudar;
  final bool habilitado;

  String get _rotulo => campo.obrigatorio ? '${campo.rotulo} *' : campo.rotulo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: switch (campo.tipo) {
        TipoCampo.texto ||
        TipoCampo.textoLongo ||
        TipoCampo.numero ||
        TipoCampo.inteiro =>
          _texto(),
        TipoCampo.data => _data(context),
        TipoCampo.selecao => _selecao(),
        TipoCampo.multiplaEscolha => _multipla(),
        TipoCampo.simNao => _simNao(),
      },
    );
  }

  Widget _texto() {
    final numerico =
        campo.tipo == TipoCampo.numero || campo.tipo == TipoCampo.inteiro;
    return TextFormField(
      initialValue: valor?.toString(),
      enabled: habilitado,
      maxLines: campo.tipo == TipoCampo.textoLongo ? 4 : 1,
      keyboardType: numerico
          ? TextInputType.numberWithOptions(
              decimal: campo.tipo == TipoCampo.numero)
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: _rotulo,
        helperText: campo.ajuda,
        suffixText: campo.unidade,
      ),
      validator: (v) => campo.validar(v),
      onChanged: (v) {
        if (numerico) {
          aoMudar(v.trim().isEmpty ? null : (lerDouble(v) ?? v));
        } else {
          aoMudar(v);
        }
      },
    );
  }

  Widget _data(BuildContext context) {
    final data = valor == null ? null : DateTime.tryParse(valor.toString());
    return FormField<String>(
      initialValue: valor?.toString(),
      validator: (_) => campo.validar(valor),
      builder: (estado) => InkWell(
        onTap: !habilitado
            ? null
            : () async {
                final escolhida = await showDatePicker(
                  context: context,
                  initialDate: data ?? DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (escolhida != null) {
                  final texto = escolhida.toIso8601String().substring(0, 10);
                  aoMudar(texto);
                  estado.didChange(texto);
                }
              },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: _rotulo,
            errorText: estado.errorText,
            suffixIcon: const Icon(Icons.calendar_today, size: 18),
          ),
          child: Text(data == null ? 'Toque para escolher' : formatarData(data)),
        ),
      ),
    );
  }

  Widget _selecao() {
    return DropdownButtonFormField<String>(
      value: campo.opcoes.contains(valor) ? valor as String : null,
      decoration: InputDecoration(labelText: _rotulo, helperText: campo.ajuda),
      items: campo.opcoes
          .map((o) => DropdownMenuItem(value: o, child: Text(o)))
          .toList(),
      onChanged: habilitado ? aoMudar : null,
      validator: (v) => campo.validar(v),
    );
  }

  Widget _multipla() {
    final selecionados = (valor as List?)?.cast<String>() ?? <String>[];
    return FormField<List<String>>(
      initialValue: selecionados,
      validator: (_) => campo.validar(selecionados),
      builder: (estado) => InputDecorator(
        decoration: InputDecoration(
          labelText: _rotulo,
          errorText: estado.errorText,
          border: InputBorder.none,
        ),
        child: Wrap(
          spacing: 6,
          children: campo.opcoes.map((o) {
            final marcado = selecionados.contains(o);
            return FilterChip(
              label: Text(o),
              selected: marcado,
              onSelected: !habilitado
                  ? null
                  : (sim) {
                      final nova = [...selecionados];
                      sim ? nova.add(o) : nova.remove(o);
                      aoMudar(nova);
                      estado.didChange(nova);
                    },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _simNao() {
    return FormField<bool>(
      initialValue: valor as bool?,
      validator: (_) => campo.validar(valor),
      builder: (estado) => InputDecorator(
        decoration: InputDecoration(
          labelText: _rotulo,
          errorText: estado.errorText,
          border: InputBorder.none,
        ),
        child: SegmentedButton<bool>(
          emptySelectionAllowed: true,
          segments: const [
            ButtonSegment(value: true, label: Text('Sim')),
            ButtonSegment(value: false, label: Text('Não')),
          ],
          selected: valor == null ? <bool>{} : {valor as bool},
          onSelectionChanged: !habilitado
              ? null
              : (s) {
                  final v = s.isEmpty ? null : s.first;
                  aoMudar(v);
                  estado.didChange(v);
                },
        ),
      ),
    );
  }
}
