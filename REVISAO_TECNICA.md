# Revisão técnica — Monitora Campo

## Escopo desta revisão

Foram feitas alterações estáticas no projeto original para fortalecer a API REST de referência e sua integração com o Flutter. Não foram executados testes automatizados, testes de interface, compilação Flutter nem testes em aparelho nesta revisão, conforme solicitado.

## Alterações

### Backend/API
- Reorganização do backend FastAPI e inicialização centralizada do SQLite.
- Fechamento garantido das conexões SQLite e ativação de WAL.
- Configuração por `.env` (`JWT_SECRET`, banco, uploads, CORS e limite de upload).
- Bloqueio de inicialização em modo `production` com segredo JWT padrão/fraco.
- Implementação de camadas cartográficas por projeto, incluindo filtragem de dados sigilosos.
- Validação no servidor de formulário/projeto, campos obrigatórios, faixas numéricas, GPS, ponto e quantidade mínima de fotos.
- Idempotência corrigida para reenvio idêntico após timeout, sem gerar falso conflito.
- Validação de extensão, assinatura do conteúdo e tamanho máximo de fotografias.
- Restrições de acesso para arquivos de coleta e histórico associado a propriedades sigilosas.
- URLs completas para documentos e relatórios, com downloads autenticados.
- Geração local de PDFs e XLSX demonstrativos válidos para exercitar o fluxo de download/compartilhamento.
- Validação de propriedade ao cadastrar unidades modelo.

### Flutter
- API REST definida como modo padrão; mock permanece disponível por `USAR_MOCK=true`.
- Inclusão do método de download autenticado de arquivos no contrato da API.
- Implementação do download binário autenticado na API HTTP.
- Implementação equivalente de download demonstrativo no mock.
- Tela de relatórios agora baixa com token e compartilha o arquivo, em vez de tentar buscar uma URL sem autenticação.
- Documentos do projeto usam o mesmo fluxo autenticado de download/compartilhamento.

### Android/configuração
- Tráfego HTTP liberado somente em debug/profile para desenvolvimento local.
- Release mantém cleartext desabilitado; produção deve usar HTTPS.
- Script de preparação Flutter não executa mais `flutter create .`, evitando sobrescrever configurações Android existentes.
- Atualização da versão do app para `1.1.0+2`.

### Documentação/entrega
- README principal atualizado para iniciar backend e conectar Flutter.
- README do backend atualizado com endpoints, configuração e limitações.
- Scripts de inicialização para Windows e Linux/macOS.
- `.env.example` e dependência `python-dotenv` adicionados.
- Testes de backend atualizados para refletir validações e endpoints novos; eles não foram executados nesta revisão.

## Verificações feitas

- Sintaxe Python de `backend/app.py` verificada com `python -m py_compile`.
- Não foi executado `pytest`.
- Não foi possível executar `flutter analyze`, `flutter test` ou `flutter build`, pois Flutter/Dart não estão instalados neste ambiente.

## Limitações restantes

- Dados de projetos, propriedades, pontos, formulários, análises, indicadores e relatórios são demonstrativos.
- Os relatórios gerados são documentos de demonstração, não relatórios oficiais.
- A API institucional Muda/PSA ainda depende de documentação, credenciais e ambiente dos responsáveis.
- Antes de produção: substituir contas demonstrativas, definir JWT_SECRET forte, CORS restrito, HTTPS, backups, política de privacidade e hospedagem segura.
- A compilação APK/AAB e validação em Android físico/emulador continuam pendentes.
