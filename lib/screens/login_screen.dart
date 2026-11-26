import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/env.dart';
import '../core/tema.dart';
import '../data/repositorio.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../widgets/comuns.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _senha = TextEditingController();
  bool _entrando = false;
  bool _verSenha = false;

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _entrando = true);

    final auth = context.read<AuthService>();
    final sync = context.read<SyncService>();
    final repo = context.read<Repositorio>();

    try {
      await auth.entrar(_email.text, _senha.text);
      sync.ativar(true);
      repo.prepararParaCampo().catchError((_) {});
    } catch (e) {
      if (mounted) mostrarMensagem(context, mensagemDoErro(e), erro: true);
    } finally {
      if (mounted) setState(() => _entrando = false);
    }
  }

  void _preencher(String email) {
    _email.text = email;
    _senha.text = '123456';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.forest, size: 72, color: Tema.verde),
                  const SizedBox(height: 8),
                  Text('Monitora Campo',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall),
                  const Text('Projetos Muda e PSA',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'E-mail',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Informe um e-mail válido'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _senha,
                    obscureText: !_verSenha,
                    decoration: InputDecoration(
                      labelText: 'Senha',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                            _verSenha ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _verSenha = !_verSenha),
                      ),
                    ),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Informe a senha' : null,
                    onFieldSubmitted: (_) => _entrar(),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _entrando ? null : _entrar,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: _entrando
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Entrar'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'O primeiro acesso precisa de internet. Depois disso dá para '
                    'abrir o app e coletar mesmo sem sinal.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  if (Env.usarMock) ...[
                    const Divider(height: 40),
                    const Text('Usuários de teste (senha 123456):',
                        textAlign: TextAlign.center),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      children: [
                        ActionChip(
                            label: const Text('Administrador'),
                            onPressed: () => _preencher('admin@monitora.com')),
                        ActionChip(
                            label: const Text('Equipe técnica'),
                            onPressed: () => _preencher('tecnico@monitora.com')),
                        ActionChip(
                            label: const Text('Empresa'),
                            onPressed: () => _preencher('empresa@monitora.com')),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
