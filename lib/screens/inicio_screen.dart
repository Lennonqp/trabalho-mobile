import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../widgets/comuns.dart';
import 'fila_screen.dart';
import 'mapa_screen.dart';
import 'nova_coleta_screen.dart';
import 'perfil_screen.dart';
import 'projetos_screen.dart';

class InicioScreen extends StatefulWidget {
  const InicioScreen({super.key});

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen> {
  int _aba = 0;

  static const _titulos = ['Projetos', 'Mapa', 'Minhas coletas', 'Perfil'];

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AuthService>().usuario!;
    final sync = context.watch<SyncService>();

    final paginas = const [
      ProjetosScreen(),
      MapaScreen(),
      FilaScreen(),
      PerfilScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titulos[_aba]),
        actions: [
          if (sync.sincronizando)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          const FaixaOffline(),
          Expanded(child: IndexedStack(index: _aba, children: paginas)),
        ],
      ),
      floatingActionButton: usuario.podeColetarEmCampo && (_aba == 0 || _aba == 2)
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NovaColetaScreen()),
              ),
              icon: const Icon(Icons.add_location_alt),
              label: const Text('Nova coleta'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (i) => setState(() => _aba = i),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.folder_outlined),
              selectedIcon: Icon(Icons.folder),
              label: 'Projetos'),
          const NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map),
              label: 'Mapa'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: sync.precisamAtencao > 0,
              label: Text('${sync.precisamAtencao}'),
              child: const Icon(Icons.assignment_outlined),
            ),
            selectedIcon: const Icon(Icons.assignment),
            label: 'Coletas',
          ),
          const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Perfil'),
        ],
      ),
    );
  }
}
