import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'config/env.dart';
import 'core/tema.dart';
import 'data/api/plataforma_api.dart';
import 'data/api/plataforma_api_http.dart';
import 'data/api/plataforma_api_mock.dart';
import 'data/local/armazenamento_seguro.dart';
import 'data/local/banco_local.dart';
import 'data/repositorio.dart';
import 'screens/inicio_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/conectividade_service.dart';
import 'services/localizacao_service.dart';
import 'services/backup_firebase.dart';
import 'services/sync_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  Intl.defaultLocale = 'pt_BR';

  // backup na nuvem (se falhar, o app funciona igual)
  await BackupFirebase.iniciar();

  final seguro = ArmazenamentoSeguro();
  final banco = BancoLocal(seguro);
  final conectividade = ConectividadeService();

  final PlataformaApi api = Env.usarMock
      ? PlataformaApiMock(estaOnline: () => conectividade.online)
      : PlataformaApiHttp();

  final repositorio = Repositorio(api, banco);
  final auth = AuthService(api, seguro, banco);
  await auth.restaurarSessao();

  final sync = SyncService(api, banco, conectividade)..ativar(auth.logado);

  runApp(
    MultiProvider(
      providers: [
        Provider<PlataformaApi>.value(value: api),
        Provider<BancoLocal>.value(value: banco),
        Provider<Repositorio>.value(value: repositorio),
        Provider<LocalizacaoService>(create: (_) => LocalizacaoService()),
        ChangeNotifierProvider.value(value: conectividade),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: sync),
      ],
      child: const MonitoraCampoApp(),
    ),
  );
}

class MonitoraCampoApp extends StatelessWidget {
  const MonitoraCampoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();

    return MaterialApp(
      title: 'Monitora Campo',
      debugShowCheckedModeBanner: false,
      theme: Tema.claro,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: auth.carregando
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : auth.logado
              ? const InicioScreen()
              : const LoginScreen(),
    );
  }
}
