// Tipos de erro que o app trata, para mostrar mensagens mais claras na tela
class FalhaApp implements Exception {
  final String mensagem;
  const FalhaApp(this.mensagem);

  @override
  String toString() => mensagem;
}

class FalhaRede extends FalhaApp {
  const FalhaRede([super.mensagem = 'Sem conexão com a plataforma. Tente novamente quando tiver sinal.']);
}

class FalhaAutenticacao extends FalhaApp {
  const FalhaAutenticacao([super.mensagem = 'Sua sessão expirou. Entre novamente.']);
}

class FalhaPermissao extends FalhaApp {
  const FalhaPermissao([super.mensagem = 'Seu perfil não tem permissão para essa ação.']);
}

// Erro 409: o registro foi alterado no servidor enquanto estava offline
class FalhaConflito extends FalhaApp {
  final Map<String, dynamic> versaoServidor;
  const FalhaConflito(this.versaoServidor)
      : super('Esse registro foi alterado por outra pessoa enquanto você estava offline.');
}

class FalhaServidor extends FalhaApp {
  final int? codigo;
  const FalhaServidor(super.mensagem, {this.codigo});
}
