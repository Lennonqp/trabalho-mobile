import 'package:flutter_test/flutter_test.dart';
import 'package:monitora_campo/core/erros.dart';
import 'package:monitora_campo/data/api/plataforma_api_mock.dart';
import 'package:monitora_campo/models/analise_agua.dart';
import 'package:monitora_campo/models/formulario.dart';
import 'package:monitora_campo/models/usuario.dart';

void main() {
  group('Validação dos campos do formulário (AM-03)', () {
    const sobrevivencia = CampoFormulario(
      chave: 'sobrevivencia',
      rotulo: 'Taxa de sobrevivência',
      tipo: TipoCampo.numero,
      obrigatorio: true,
      minimo: 0,
      maximo: 100,
    );

    test('campo obrigatório vazio dá erro', () {
      expect(sobrevivencia.validar(null), 'Campo obrigatório');
      expect(sobrevivencia.validar('  '), 'Campo obrigatório');
    });

    test('respeita mínimo e máximo', () {
      expect(sobrevivencia.validar('120'), isNotNull);
      expect(sobrevivencia.validar('-1'), isNotNull);
      expect(sobrevivencia.validar('87,5'), isNull);
    });

    test('inteiro não aceita decimal', () {
      const mudas = CampoFormulario(
          chave: 'mudas', rotulo: 'Mudas', tipo: TipoCampo.inteiro);
      expect(mudas.validar('10.5'), isNotNull);
      expect(mudas.validar('10'), isNull);
    });
  });

  group('Comparação com limites de referência (AM-07)', () {
    const limite = LimiteReferencia(parametro: 'pH', minimo: 6, maximo: 9);

    test('classifica dentro, acima e abaixo', () {
      expect(const ResultadoParametro(parametro: 'pH', valor: 7, limite: limite).situacao,
          SituacaoParametro.dentro);
      expect(const ResultadoParametro(parametro: 'pH', valor: 9.5, limite: limite).situacao,
          SituacaoParametro.acima);
      expect(const ResultadoParametro(parametro: 'pH', valor: 5.2, limite: limite).situacao,
          SituacaoParametro.abaixo);
    });

    test('sem limite informado não classifica', () {
      expect(const ResultadoParametro(parametro: 'Cor', valor: 15).situacao,
          SituacaoParametro.semReferencia);
    });
  });

  group('Permissões por perfil (AM-01)', () {
    test('empresa não vê sigiloso nem coleta', () {
      const empresa = Usuario(id: '3', nome: 'E', email: 'e', perfil: Perfil.empresa);
      expect(empresa.podeAcessar(NivelAcesso.sigiloso), isFalse);
      expect(empresa.podeAcessar(NivelAcesso.aberto), isTrue);
      expect(empresa.podeColetarEmCampo, isFalse);
    });

    test('técnico coleta e vê sigiloso', () {
      const tecnico = Usuario(id: '2', nome: 'T', email: 't', perfil: Perfil.tecnico);
      expect(tecnico.podeAcessar(NivelAcesso.sigiloso), isTrue);
      expect(tecnico.podeColetarEmCampo, isTrue);
    });
  });

  group('Fila local (AM-04)', () {
    test('registro vai e volta do banco sem perder nada', () {
      final r = RegistroCampo(
        idLocal: 'abc',
        formularioId: 'f1',
        formularioTitulo: 'Vistoria',
        projetoId: 'p1',
        respostas: {'sobrevivencia': 90.0, 'invasoras': ['Leucena']},
        latitude: -22.4,
        longitude: -47.5,
        fotos: [FotoCampo(caminhoLocal: '/x.jpg', tiradaEm: DateTime(2026, 11, 1))],
        criadoEm: DateTime(2026, 11, 1, 10),
        autorId: 'u2',
        autorNome: 'Rafael',
      );
      final volta = RegistroCampo.doBanco(r.paraBanco());
      expect(volta.idLocal, 'abc');
      expect(volta.respostas['invasoras'], ['Leucena']);
      expect(volta.fotos.single.caminhoLocal, '/x.jpg');
      expect(volta.status, StatusSync.pendente);
    });
  });

  group('API simulada: sincronização sem duplicar', () {
    late PlataformaApiMock api;

    setUp(() async {
      api = PlataformaApiMock(estaOnline: () => true);
      final login = await api.login('tecnico@monitora.com', '123456');
      api.token = login['token'] as String;
    });

    Map<String, dynamic> registro({int versaoBase = 0, String obs = 'ok'}) => {
          'id_cliente': 'uuid-1',
          'formulario_id': 'f1',
          'projeto_id': 'p1',
          'respostas': {'observacoes': obs},
          'coletado_em': '2026-11-01T10:00:00',
          'versao_base': versaoBase,
        };

    test('reenviar o mesmo id_cliente não cria outro registro', () async {
      final primeiro = await api.post('/registros', registro());
      final segundo = await api.post('/registros', registro());
      expect(segundo['id'], primeiro['id']);
      expect(segundo['versao'], 1);
    });

    test('versão desatualizada gera conflito', () async {
      await api.post('/registros', registro());
      api.simularEdicaoExterna(); // servidor vai para a versão 2
      expect(
        () => api.post('/registros', registro(versaoBase: 1, obs: 'mudei')),
        throwsA(isA<FalhaConflito>()),
      );
    });

    test('empresa não pode enviar coleta', () async {
      final login = await api.login('empresa@monitora.com', '123456');
      api.token = login['token'] as String;
      expect(() => api.post('/registros', registro()),
          throwsA(isA<FalhaPermissao>()));
    });
  });
}
