import 'package:intl/intl.dart';

final _data = DateFormat('dd/MM/yyyy');
final _dataHora = DateFormat('dd/MM/yyyy HH:mm');

String formatarData(DateTime? d) => d == null ? '-' : _data.format(d.toLocal());

String formatarDataHora(DateTime? d) =>
    d == null ? '-' : _dataHora.format(d.toLocal());

String formatarCoordenada(double? lat, double? lng) {
  if (lat == null || lng == null) return 'Sem coordenada';
  return '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';
}

DateTime? lerData(dynamic valor) {
  if (valor == null) return null;
  return DateTime.tryParse(valor.toString());
}

double? lerDouble(dynamic valor) {
  if (valor == null) return null;
  if (valor is num) return valor.toDouble();
  return double.tryParse(valor.toString().replaceAll(',', '.'));
}
