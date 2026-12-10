import 'dart:math';

import '../../core/erros.dart';
import 'plataforma_api.dart';

// API demonstrativa opcional para apresentações isoladas sem servidor.
// Usuários (senha 123456): admin@monitora.com, tecnico@monitora.com e empresa@monitora.com
class PlataformaApiMock implements PlataformaApi {
  PlataformaApiMock({required this.estaOnline});

  final bool Function() estaOnline;

  String? _token;
  final _aleatorio = Random();

  @override
  set token(String? valor) => _token = valor;

  // ---------- dados de exemplo ----------
  static const _usuarios = {
    'admin@monitora.com': {
      'id': 'u1',
      'nome': 'Carla Mendes',
      'email': 'admin@monitora.com',
      'perfil': 'administrador',
      'projetos': <String>[],
    },
    'tecnico@monitora.com': {
      'id': 'u2',
      'nome': 'Rafael Souza',
      'email': 'tecnico@monitora.com',
      'perfil': 'tecnico',
      'projetos': ['p1', 'p2'],
    },
    'empresa@monitora.com': {
      'id': 'u3',
      'nome': 'Águas do Vale S.A.',
      'email': 'empresa@monitora.com',
      'perfil': 'empresa',
      'projetos': ['p2'],
    },
  };

  final _projetos = <Map<String, dynamic>>[
    {
      'id': 'p1',
      'nome': 'Muda Ribeirão Claro',
      'tipo': 'muda',
      'descricao':
          'Recomposição de mata ciliar e áreas de preservação permanente ao longo do Ribeirão Claro.',
      'municipio': 'Rio Claro - SP',
      'inicio': '2025-03-01',
      'fim_previsto': '2027-02-28',
      'nivel_acesso': 'aberto',
      'etapas': [
        {'id': 'e1', 'nome': 'Diagnóstico das propriedades', 'inicio': '2025-03-01', 'fim': '2025-06-30', 'status': 'concluida'},
        {'id': 'e2', 'nome': 'Isolamento e cercamento', 'inicio': '2025-07-01', 'fim': '2025-10-31', 'status': 'concluida'},
        {'id': 'e3', 'nome': 'Plantio das mudas', 'inicio': '2025-11-01', 'fim': '2026-03-31', 'status': 'concluida'},
        {'id': 'e4', 'nome': 'Manutenção e replantio', 'inicio': '2026-04-01', 'fim': '2026-12-31', 'status': 'em_andamento'},
        {'id': 'e5', 'nome': 'Monitoramento final', 'inicio': '2027-01-01', 'fim': '2027-02-28', 'status': 'pendente'},
      ],
      'documentos': [
        {'id': 'd1', 'titulo': 'Plano de trabalho', 'url': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf', 'tipo': 'pdf', 'nivel_acesso': 'aberto'},
        {'id': 'd2', 'titulo': 'Termos de adesão dos proprietários', 'url': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf', 'tipo': 'pdf', 'nivel_acesso': 'sigiloso'},
      ],
    },
    {
      'id': 'p2',
      'nome': 'PSA Nascentes do Corumbataí',
      'tipo': 'psa',
      'descricao':
          'Pagamento por serviços ambientais para proprietários que protegem nascentes da bacia do Corumbataí.',
      'municipio': 'Corumbataí - SP',
      'inicio': '2024-08-01',
      'fim_previsto': '2026-12-31',
      'nivel_acesso': 'aberto',
      'etapas': [
        {'id': 'e6', 'nome': 'Seleção das propriedades', 'inicio': '2024-08-01', 'fim': '2024-11-30', 'status': 'concluida'},
        {'id': 'e7', 'nome': 'Assinatura dos contratos', 'inicio': '2024-12-01', 'fim': '2025-03-31', 'status': 'concluida'},
        {'id': 'e8', 'nome': 'Monitoramento trimestral', 'inicio': '2025-04-01', 'fim': '2026-10-31', 'status': 'em_andamento'},
        {'id': 'e9', 'nome': 'Avaliação de resultados', 'inicio': '2026-11-01', 'fim': '2026-12-31', 'status': 'pendente'},
      ],
      'documentos': [
        {'id': 'd3', 'titulo': 'Edital do programa', 'url': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf', 'tipo': 'pdf', 'nivel_acesso': 'aberto'},
        {'id': 'd4', 'titulo': 'Valores de pagamento por propriedade', 'url': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf', 'tipo': 'pdf', 'nivel_acesso': 'sigiloso'},
      ],
    },
  ];

  final _propriedades = <Map<String, dynamic>>[
    {'id': 'pr1', 'projeto_id': 'p1', 'nome': 'Sítio Boa Vista', 'proprietario': 'José Almeida', 'latitude': -22.3985, 'longitude': -47.5612, 'area_ha': 24.5, 'nivel_acesso': 'aberto'},
    {'id': 'pr2', 'projeto_id': 'p1', 'nome': 'Fazenda Santa Rita', 'proprietario': 'Maria Oliveira', 'latitude': -22.4120, 'longitude': -47.5480, 'area_ha': 86.0, 'nivel_acesso': 'aberto'},
    {'id': 'pr3', 'projeto_id': 'p2', 'nome': 'Chácara Recanto', 'proprietario': 'Antônio Lima', 'latitude': -22.2210, 'longitude': -47.6250, 'area_ha': 12.3, 'nivel_acesso': 'aberto'},
    {'id': 'pr4', 'projeto_id': 'p2', 'nome': 'Sítio São Pedro', 'proprietario': 'Família Prado', 'latitude': -22.2350, 'longitude': -47.6090, 'area_ha': 41.8, 'nivel_acesso': 'sigiloso'},
  ];

  final _areas = <Map<String, dynamic>>[
    {'id': 'a1', 'propriedade_id': 'pr1', 'nome': 'APP do ribeirão', 'tipo': 'Recomposição', 'contorno': [[-22.3970, -47.5630], [-22.3972, -47.5595], [-22.3995, -47.5592], [-22.3993, -47.5628]]},
    {'id': 'a2', 'propriedade_id': 'pr2', 'nome': 'Faixa ciliar norte', 'tipo': 'Recomposição', 'contorno': [[-22.4100, -47.5500], [-22.4102, -47.5460], [-22.4125, -47.5458], [-22.4123, -47.5498]]},
    {'id': 'a3', 'propriedade_id': 'pr3', 'nome': 'Nascente principal', 'tipo': 'Proteção de nascente', 'contorno': [[-22.2200, -47.6262], [-22.2201, -47.6240], [-22.2219, -47.6239], [-22.2218, -47.6261]]},
    {'id': 'a4', 'propriedade_id': 'pr4', 'nome': 'Nascente do brejo', 'tipo': 'Proteção de nascente', 'contorno': [[-22.2340, -47.6105], [-22.2341, -47.6078], [-22.2362, -47.6077], [-22.2361, -47.6104]]},
  ];

  final _pontos = <Map<String, dynamic>>[
    {'id': 'pt1', 'projeto_id': 'p1', 'propriedade_id': 'pr1', 'codigo': 'RC-01', 'descricao': 'Ribeirão, montante da APP', 'latitude': -22.3975, 'longitude': -47.5625, 'tipo': 'agua'},
    {'id': 'pt2', 'projeto_id': 'p1', 'propriedade_id': 'pr2', 'codigo': 'RC-02', 'descricao': 'Ribeirão, jusante da fazenda', 'latitude': -22.4118, 'longitude': -47.5465, 'tipo': 'agua'},
    {'id': 'pt3', 'projeto_id': 'p1', 'propriedade_id': 'pr1', 'codigo': 'RC-V1', 'descricao': 'Parcela de plantio 1', 'latitude': -22.3988, 'longitude': -47.5605, 'tipo': 'vegetacao'},
    {'id': 'pt4', 'projeto_id': 'p2', 'propriedade_id': 'pr3', 'codigo': 'NC-01', 'descricao': 'Olho d\'água da nascente principal', 'latitude': -22.2209, 'longitude': -47.6251, 'tipo': 'agua'},
    {'id': 'pt5', 'projeto_id': 'p2', 'propriedade_id': 'pr4', 'codigo': 'NC-02', 'descricao': 'Nascente do brejo', 'latitude': -22.2352, 'longitude': -47.6092, 'tipo': 'agua'},
  ];

  final _camadas = <String, List<Map<String, dynamic>>>{
    'p1': [
      {'id': 'c1', 'nome': 'Limite da microbacia', 'tipo': 'poligonos', 'nivel_acesso': 'aberto', 'poligonos': [[[-22.390, -47.575], [-22.390, -47.540], [-22.420, -47.538], [-22.422, -47.572]]]},
    ],
    'p2': [
      {'id': 'c2', 'nome': 'Bacia de contribuição', 'tipo': 'poligonos', 'nivel_acesso': 'aberto', 'poligonos': [[[-22.212, -47.640], [-22.210, -47.598], [-22.245, -47.596], [-22.246, -47.638]]]},
      {'id': 'c3', 'nome': 'Croqui das propriedades contratadas', 'tipo': 'poligonos', 'nivel_acesso': 'sigiloso', 'poligonos': [[[-22.218, -47.630], [-22.218, -47.620], [-22.225, -47.620], [-22.225, -47.630]], [[-22.231, -47.614], [-22.231, -47.604], [-22.239, -47.604], [-22.239, -47.614]]]},
    ],
  };

  static const _limites = {
    'pH': {'parametro': 'pH', 'minimo': 6.0, 'maximo': 9.0, 'fonte': 'CONAMA 357/2005 - Classe 2'},
    'Oxigênio dissolvido': {'parametro': 'Oxigênio dissolvido', 'minimo': 5.0, 'fonte': 'CONAMA 357/2005 - Classe 2'},
    'Turbidez': {'parametro': 'Turbidez', 'maximo': 100.0, 'fonte': 'CONAMA 357/2005 - Classe 2'},
    'DBO': {'parametro': 'DBO', 'maximo': 5.0, 'fonte': 'CONAMA 357/2005 - Classe 2'},
    'Coliformes termotolerantes': {'parametro': 'Coliformes termotolerantes', 'maximo': 1000.0, 'fonte': 'CONAMA 357/2005 - Classe 2'},
    'Nitrato': {'parametro': 'Nitrato', 'maximo': 10.0, 'fonte': 'CONAMA 357/2005 - Classe 2'},
  };

  static const _unidades = {
    'pH': '',
    'Oxigênio dissolvido': 'mg/L',
    'Turbidez': 'UNT',
    'DBO': 'mg/L',
    'Coliformes termotolerantes': 'NMP/100mL',
    'Nitrato': 'mg/L',
  };

  late final List<Map<String, dynamic>> _analises = _gerarAnalises();

  List<Map<String, dynamic>> _gerarAnalises() {
    Map<String, dynamic> analise(String id, String ponto, String data,
        Map<String, double> valores) {
      return {
        'id': id,
        'ponto_coleta_id': ponto,
        'data_coleta': data,
        'laboratorio': 'Laboratório de Saneamento Regional',
        'url_laudo': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf',
        'resultados': valores.entries
            .map((e) => {
                  'parametro': e.key,
                  'valor': e.value,
                  'unidade': _unidades[e.key],
                  'limite': _limites[e.key],
                })
            .toList(),
      };
    }

    return [
      analise('an1', 'pt1', '2026-02-10', {'pH': 6.8, 'Oxigênio dissolvido': 6.2, 'Turbidez': 45, 'DBO': 3.1, 'Coliformes termotolerantes': 820, 'Nitrato': 2.4}),
      analise('an2', 'pt1', '2026-05-12', {'pH': 7.1, 'Oxigênio dissolvido': 5.8, 'Turbidez': 112, 'DBO': 4.2, 'Coliformes termotolerantes': 1350, 'Nitrato': 3.0}),
      analise('an3', 'pt1', '2026-08-18', {'pH': 7.0, 'Oxigênio dissolvido': 6.5, 'Turbidez': 38, 'DBO': 2.7, 'Coliformes termotolerantes': 640, 'Nitrato': 2.1}),
      analise('an4', 'pt2', '2026-05-12', {'pH': 6.4, 'Oxigênio dissolvido': 4.6, 'Turbidez': 88, 'DBO': 5.6, 'Coliformes termotolerantes': 980, 'Nitrato': 4.8}),
      analise('an5', 'pt4', '2026-04-03', {'pH': 6.6, 'Oxigênio dissolvido': 7.4, 'Turbidez': 6, 'DBO': 1.2, 'Coliformes termotolerantes': 120, 'Nitrato': 0.9}),
      analise('an6', 'pt4', '2026-09-22', {'pH': 6.7, 'Oxigênio dissolvido': 7.1, 'Turbidez': 9, 'DBO': 1.5, 'Coliformes termotolerantes': 210, 'Nitrato': 1.1}),
      analise('an7', 'pt5', '2026-09-22', {'pH': 5.7, 'Oxigênio dissolvido': 6.0, 'Turbidez': 15, 'DBO': 2.0, 'Coliformes termotolerantes': 300, 'Nitrato': 1.4}),
    ];
  }

  final _formularios = <Map<String, dynamic>>[
    {
      'id': 'f1',
      'titulo': 'Vistoria de recomposição florestal',
      'descricao': 'Acompanhamento das áreas plantadas.',
      'projetos': ['p1'],
      'exige_gps': true,
      'minimo_fotos': 1,
      'versao': 3,
      'campos': [
        {'chave': 'data_vistoria', 'rotulo': 'Data da vistoria', 'tipo': 'data', 'obrigatorio': true},
        {'chave': 'mudas_plantadas', 'rotulo': 'Mudas plantadas na parcela', 'tipo': 'inteiro', 'minimo': 0},
        {'chave': 'sobrevivencia', 'rotulo': 'Taxa de sobrevivência', 'tipo': 'numero', 'obrigatorio': true, 'minimo': 0, 'maximo': 100, 'unidade': '%'},
        {'chave': 'formigas', 'rotulo': 'Presença de formigas cortadeiras?', 'tipo': 'sim_nao'},
        {'chave': 'cercamento', 'rotulo': 'Estado do cercamento', 'tipo': 'selecao', 'obrigatorio': true, 'opcoes': ['Bom', 'Regular', 'Ruim', 'Inexistente']},
        {'chave': 'invasoras', 'rotulo': 'Espécies invasoras observadas', 'tipo': 'multipla', 'opcoes': ['Braquiária', 'Leucena', 'Capim-colonião', 'Nenhuma']},
        {'chave': 'observacoes', 'rotulo': 'Observações', 'tipo': 'texto_longo'},
      ],
    },
    {
      'id': 'f2',
      'titulo': 'Monitoramento de nascente',
      'descricao': 'Visita trimestral às nascentes contratadas.',
      'projetos': ['p2'],
      'exige_gps': true,
      'minimo_fotos': 1,
      'versao': 2,
      'campos': [
        {'chave': 'vazao', 'rotulo': 'Vazão estimada', 'tipo': 'numero', 'unidade': 'L/s', 'minimo': 0, 'obrigatorio': true},
        {'chave': 'cor_agua', 'rotulo': 'Aspecto da água', 'tipo': 'selecao', 'opcoes': ['Límpida', 'Levemente turva', 'Turva']},
        {'chave': 'cercada', 'rotulo': 'Nascente cercada?', 'tipo': 'sim_nao', 'obrigatorio': true},
        {'chave': 'acesso_gado', 'rotulo': 'Sinais de acesso de gado?', 'tipo': 'sim_nao'},
        {'chave': 'observacoes', 'rotulo': 'Observações', 'tipo': 'texto_longo'},
      ],
    },
    {
      'id': 'f3',
      'titulo': 'Coleta de amostra de água',
      'descricao': 'Registro da coleta que vai para o laboratório.',
      'projetos': ['p1', 'p2'],
      'exige_gps': true,
      'minimo_fotos': 0,
      'versao': 1,
      'campos': [
        {'chave': 'frasco', 'rotulo': 'Código do frasco', 'tipo': 'texto', 'obrigatorio': true},
        {'chave': 'temperatura', 'rotulo': 'Temperatura da água', 'tipo': 'numero', 'unidade': '°C'},
        {'chave': 'tempo', 'rotulo': 'Condição do tempo', 'tipo': 'selecao', 'opcoes': ['Sol', 'Nublado', 'Chuva nas últimas 24h']},
        {'chave': 'observacoes', 'rotulo': 'Observações', 'tipo': 'texto_longo'},
      ],
    },
  ];

  final _indicadores = <String, Map<String, dynamic>>{
    'p1': {
      'resumo': {'planejadas': 48, 'realizadas': 37, 'pendentes': 11},
      'indicadores': [
        {'id': 'i1', 'projeto_id': 'p1', 'nome': 'Mudas plantadas', 'valor': 12450, 'meta': 20000, 'unidade': 'mudas', 'serie': [
          {'rotulo': 'Nov', 'valor': 2100}, {'rotulo': 'Dez', 'valor': 5300}, {'rotulo': 'Jan', 'valor': 8200}, {'rotulo': 'Fev', 'valor': 10900}, {'rotulo': 'Mar', 'valor': 12450}]},
        {'id': 'i2', 'projeto_id': 'p1', 'nome': 'Área em recomposição', 'valor': 38.5, 'meta': 50, 'unidade': 'ha', 'serie': [
          {'rotulo': 'Nov', 'valor': 8}, {'rotulo': 'Dez', 'valor': 17}, {'rotulo': 'Jan', 'valor': 26}, {'rotulo': 'Fev', 'valor': 33}, {'rotulo': 'Mar', 'valor': 38.5}]},
        {'id': 'i3', 'projeto_id': 'p1', 'nome': 'Sobrevivência média das mudas', 'valor': 87, 'meta': 85, 'unidade': '%', 'serie': [
          {'rotulo': 'Mai', 'valor': 92}, {'rotulo': 'Jul', 'valor': 89}, {'rotulo': 'Set', 'valor': 87}]},
      ],
    },
    'p2': {
      'resumo': {'planejadas': 32, 'realizadas': 27, 'pendentes': 5},
      'indicadores': [
        {'id': 'i4', 'projeto_id': 'p2', 'nome': 'Nascentes protegidas', 'valor': 14, 'meta': 20, 'unidade': 'nascentes', 'serie': [
          {'rotulo': 'T1', 'valor': 6}, {'rotulo': 'T2', 'valor': 9}, {'rotulo': 'T3', 'valor': 12}, {'rotulo': 'T4', 'valor': 14}]},
        {'id': 'i5', 'projeto_id': 'p2', 'nome': 'Propriedades com contrato', 'valor': 9, 'meta': 12, 'unidade': 'propriedades', 'serie': []},
        {'id': 'i6', 'projeto_id': 'p2', 'nome': 'Área conservada', 'valor': 112, 'meta': 150, 'unidade': 'ha', 'serie': [
          {'rotulo': 'T1', 'valor': 60}, {'rotulo': 'T2', 'valor': 81}, {'rotulo': 'T3', 'valor': 97}, {'rotulo': 'T4', 'valor': 112}]},
      ],
    },
  };

  final _relatorios = <Map<String, dynamic>>[
    {'id': 'r1', 'projeto_id': 'p1', 'titulo': 'Relatório trimestral - 3º tri 2026', 'formato': 'pdf', 'url': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf', 'gerado_em': '2026-10-05', 'nivel_acesso': 'aberto'},
    {'id': 'r2', 'projeto_id': 'p1', 'titulo': 'Planilha de vistorias', 'formato': 'xlsx', 'url': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf', 'gerado_em': '2026-10-05', 'nivel_acesso': 'aberto'},
    {'id': 'r3', 'projeto_id': 'p2', 'titulo': 'Relatório de qualidade da água', 'formato': 'pdf', 'url': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf', 'gerado_em': '2026-10-10', 'nivel_acesso': 'aberto'},
    {'id': 'r4', 'projeto_id': 'p2', 'titulo': 'Demonstrativo de pagamentos PSA', 'formato': 'xlsx', 'url': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf', 'gerado_em': '2026-10-10', 'nivel_acesso': 'sigiloso'},
  ];

  final _unidadesModelo = <Map<String, dynamic>>[
    {
      'id': 'um1',
      'projeto_id': 'p1',
      'propriedade_id': 'pr1',
      'nome': 'UM Sítio Boa Vista',
      'praticas': ['Terraceamento', 'Plantio em nível', 'Cobertura morta'],
      'acompanhamentos': [
        {'data': '2026-06-15', 'observacao': 'Terraços em bom estado depois das chuvas.', 'autor': 'Rafael Souza'},
      ],
      'indicadores': {'Perda de solo estimada (t/ha/ano)': 4.2, 'Cobertura do solo (%)': 78},
    },
  ];

  // registros que "chegaram no servidor", pelo id_cliente
  final _registros = <String, Map<String, dynamic>>{};
  final _historico = <String, List<Map<String, dynamic>>>{};

  @override
  Future<Map<String, dynamic>> login(String email, String senha) async {
    await _simularRede();
    final usuario = _usuarios[email.trim().toLowerCase()];
    if (usuario == null || senha != '123456') {
      throw const FalhaServidor('E-mail ou senha inválidos.', codigo: 401);
    }
    return {'token': 'mock-${usuario['id']}', 'usuario': usuario};
  }

  @override
  Future<dynamic> get(String caminho) async {
    await _simularRede();
    final usuario = _usuarioLogado();
    final partes = caminho.split('?').first.split('/').where((s) => s.isNotEmpty).toList();

    bool visivel(Map m) =>
        m['nivel_acesso'] != 'sigiloso' || usuario['perfil'] != 'empresa';

    bool participa(String projetoId) =>
        usuario['perfil'] == 'administrador' ||
        (usuario['projetos'] as List).contains(projetoId);

    void exigirProjeto(String id) {
      if (!participa(id)) throw const FalhaPermissao();
    }

    switch (partes) {
      case ['projetos']:
        return _projetos
            .where((p) => participa(p['id']) && visivel(p))
            .map((p) => _filtrarDocumentos(p, visivel))
            .toList();

      case ['projetos', final id]:
        exigirProjeto(id);
        return _filtrarDocumentos(
            _projetos.firstWhere((p) => p['id'] == id), visivel);

      case ['projetos', final id, 'propriedades']:
        exigirProjeto(id);
        return _propriedades
            .where((p) => p['projeto_id'] == id && visivel(p))
            .toList();

      case ['propriedades', final id, 'areas']:
        return _areas.where((a) => a['propriedade_id'] == id).toList();

      case ['projetos', final id, 'pontos']:
        exigirProjeto(id);
        final propsVisiveis = _propriedades
            .where((p) => p['projeto_id'] == id && visivel(p))
            .map((p) => p['id'])
            .toSet();
        return _pontos
            .where((p) =>
                p['projeto_id'] == id &&
                propsVisiveis.contains(p['propriedade_id']))
            .toList();

      case ['projetos', final id, 'camadas']:
        exigirProjeto(id);
        return (_camadas[id] ?? []).where(visivel).toList();

      case ['formularios']:
        return _formularios;

      case ['pontos', final id, 'analises']:
        return _analises.where((a) => a['ponto_coleta_id'] == id).toList();

      case ['projetos', final id, 'indicadores']:
        exigirProjeto(id);
        return _indicadores[id] ?? {'resumo': {}, 'indicadores': []};

      case ['projetos', final id, 'relatorios']:
        exigirProjeto(id);
        return _relatorios
            .where((r) => r['projeto_id'] == id && visivel(r))
            .toList();

      case ['modulos']:
        return {'unidades_modelo': true};

      case ['projetos', final id, 'unidades-modelo']:
        exigirProjeto(id);
        return _unidadesModelo.where((u) => u['projeto_id'] == id).toList();

      case ['registros', final id, 'historico']:
        return _historico[id] ?? [];
    }

    throw FalhaServidor('Rota não encontrada: $caminho', codigo: 404);
  }

  @override
  Future<Map<String, dynamic>> post(
      String caminho, Map<String, dynamic> corpo) async {
    await _simularRede();
    final usuario = _usuarioLogado();
    final podeEscrever = usuario['perfil'] != 'empresa';

    switch (caminho) {
      case '/registros':
        if (!podeEscrever) throw const FalhaPermissao();
        return _receberRegistro(corpo, usuario);

      case '/unidades-modelo':
        if (!podeEscrever) throw const FalhaPermissao();
        final nova = {
          'id': 'um${_unidadesModelo.length + 1}',
          ...corpo,
          'acompanhamentos': [],
          'indicadores': {},
        };
        _unidadesModelo.add(nova);
        return nova;
    }

    final acomp = RegExp(r'^/unidades-modelo/([^/]+)/acompanhamentos$')
        .firstMatch(caminho);
    if (acomp != null) {
      if (!podeEscrever) throw const FalhaPermissao();
      final unidade =
          _unidadesModelo.firstWhere((u) => u['id'] == acomp.group(1));
      final item = {
        'data': DateTime.now().toIso8601String(),
        'observacao': corpo['observacao'],
        'autor': usuario['nome'],
      };
      (unidade['acompanhamentos'] as List).add(item);
      return item;
    }

    throw FalhaServidor('Rota não encontrada: $caminho', codigo: 404);
  }

  @override
  Future<List<int>> baixarArquivo(String url) async {
    await _simularRede();
    return 'Arquivo demonstrativo do modo mock: $url'.codeUnits;
  }

  // No modo simulado os links já são PDFs públicos de exemplo, então abre direto.
  @override
  String linkParaNavegador(String url) => url;

  @override
  Future<String> enviarArquivo(List<int> bytes, String idCliente) async {
    await _simularRede(lento: true);
    return 'https://arquivos.plataforma.exemplo/fotos/$idCliente.jpg';
  }

  // Regras da sincronização:
  // - id novo: cria
  // - mesmo id e mesma versão: só devolve o que já existe (não duplica)
  // - versão mais antiga que a do servidor: conflito (409)
  Map<String, dynamic> _receberRegistro(
      Map<String, dynamic> corpo, Map<String, dynamic> usuario) {
    final idCliente = corpo['id_cliente'] as String;
    final versaoBase = (corpo['versao_base'] as int?) ?? 0;
    final agora = DateTime.now().toIso8601String();
    final existente = _registros[idCliente];

    if (existente == null) {
      final novo = {
        ...corpo,
        'id': 'reg${_registros.length + 1}',
        'versao': 1,
        'sincronizado_em': agora,
        'autor': usuario['nome'],
      };
      _registros[idCliente] = novo;
      _historico[novo['id']] = [
        {'data': agora, 'autor': usuario['nome'], 'acao': 'Criado', 'detalhe': 'Coletado em ${corpo['coletado_em']}'},
      ];
      if (corpo['formulario_id'] == 'analise_agua') _criarAnaliseDoRegistro(corpo);
      return novo;
    }

    final versaoServidor = existente['versao'] as int;
    if (versaoBase < versaoServidor && versaoBase != 0) {
      throw FalhaConflito(existente);
    }

    final mudou = existente['respostas'].toString() != corpo['respostas'].toString();
    if (versaoBase == 0 || !mudou) {
      return existente;
    }

    final atualizado = {
      ...existente,
      ...corpo,
      'versao': versaoServidor + 1,
      'sincronizado_em': agora,
    };
    _registros[idCliente] = atualizado;
    _historico[existente['id']]!.add({
      'data': agora,
      'autor': usuario['nome'],
      'acao': 'Editado',
      'detalhe': 'Versão ${versaoServidor + 1}',
    });
    return atualizado;
  }

  void _criarAnaliseDoRegistro(Map<String, dynamic> corpo) {
    final respostas = Map<String, dynamic>.from(corpo['respostas']);
    final resultados = <Map<String, dynamic>>[];
    respostas.forEach((chave, valor) {
      if (_limites.containsKey(chave) && valor != null && valor != '') {
        resultados.add({
          'parametro': chave,
          'valor': double.tryParse(valor.toString().replaceAll(',', '.')),
          'unidade': _unidades[chave],
          'limite': _limites[chave],
        });
      }
    });
    _analises.add({
      'id': 'an${_analises.length + 1}',
      'ponto_coleta_id': corpo['ponto_coleta_id'],
      'data_coleta': respostas['data_coleta'] ?? corpo['coletado_em'],
      'laboratorio': respostas['laboratorio'] ?? '',
      'resultados': resultados,
    });
  }

  // Usado na tela de perfil para mostrar o conflito funcionando
  String? simularEdicaoExterna() {
    if (_registros.isEmpty) return null;
    final ultimo = _registros.values.last;
    final respostas = Map<String, dynamic>.from(ultimo['respostas']);
    respostas['observacoes'] = 'Ajustado pela coordenação na plataforma web.';
    ultimo['respostas'] = respostas;
    ultimo['versao'] = (ultimo['versao'] as int) + 1;
    _historico[ultimo['id']]!.add({
      'data': DateTime.now().toIso8601String(),
      'autor': 'Carla Mendes (web)',
      'acao': 'Editado',
      'detalhe': 'Observações alteradas na plataforma',
    });
    return ultimo['id_cliente'] as String;
  }

  Map<String, dynamic> _usuarioLogado() {
    final id = _token?.replaceFirst('mock-', '');
    final usuario = _usuarios.values.where((u) => u['id'] == id);
    if (usuario.isEmpty) throw const FalhaAutenticacao();
    return Map<String, dynamic>.from(usuario.first);
  }

  Map<String, dynamic> _filtrarDocumentos(
      Map<String, dynamic> projeto, bool Function(Map) visivel) {
    return {
      ...projeto,
      'documentos': (projeto['documentos'] as List)
          .cast<Map>()
          .where(visivel)
          .toList(),
    };
  }

  Future<void> _simularRede({bool lento = false}) async {
    if (!estaOnline()) throw const FalhaRede();
    final base = lento ? 700 : 250;
    await Future.delayed(Duration(milliseconds: base + _aleatorio.nextInt(400)));
    if (!estaOnline()) throw const FalhaRede();
  }
}
