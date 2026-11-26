// Perfis pedidos no requisito AM-01
enum Perfil { administrador, tecnico, empresa }

extension PerfilTexto on Perfil {
  String get rotulo => switch (this) {
        Perfil.administrador => 'Administrador',
        Perfil.tecnico => 'Equipe técnica',
        Perfil.empresa => 'Empresa contratante',
      };

  static Perfil deApi(String valor) => switch (valor) {
        'administrador' || 'admin' => Perfil.administrador,
        'tecnico' || 'equipe_tecnica' => Perfil.tecnico,
        _ => Perfil.empresa,
      };
}

enum NivelAcesso { aberto, sigiloso }

NivelAcesso nivelDeApi(dynamic valor) =>
    valor == 'sigiloso' ? NivelAcesso.sigiloso : NivelAcesso.aberto;

class Usuario {
  final String id;
  final String nome;
  final String email;
  final Perfil perfil;

  final List<String> projetosVinculados;

  const Usuario({
    required this.id,
    required this.nome,
    required this.email,
    required this.perfil,
    this.projetosVinculados = const [],
  });

  // A API já filtra os dados, mas uso essas regras para esconder botões e telas
  bool get podeVerSigiloso => perfil != Perfil.empresa;

  bool get podeColetarEmCampo =>
      perfil == Perfil.tecnico || perfil == Perfil.administrador;

  bool get podeRegistrarAnalise =>
      perfil == Perfil.tecnico || perfil == Perfil.administrador;

  bool get podeEditarUnidadeModelo => podeColetarEmCampo;

  bool podeAcessar(NivelAcesso nivel) =>
      nivel == NivelAcesso.aberto || podeVerSigiloso;

  bool participaDoProjeto(String projetoId) =>
      perfil == Perfil.administrador || projetosVinculados.contains(projetoId);

  factory Usuario.fromJson(Map<String, dynamic> json) => Usuario(
        id: json['id'].toString(),
        nome: json['nome'] ?? '',
        email: json['email'] ?? '',
        perfil: PerfilTexto.deApi(json['perfil'] ?? ''),
        projetosVinculados:
            (json['projetos'] as List? ?? []).map((e) => e.toString()).toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'email': email,
        'perfil': perfil.name,
        'projetos': projetosVinculados,
      };
}
