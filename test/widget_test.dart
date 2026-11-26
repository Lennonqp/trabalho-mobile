import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monitora_campo/widgets/comuns.dart';

void main() {
  testWidgets('selo de sigiloso aparece na tela', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SeloSigiloso())));
    expect(find.text('Sigiloso'), findsOneWidget);
  });
}
