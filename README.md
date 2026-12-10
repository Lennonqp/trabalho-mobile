# Monitora Campo — Android (Flutter)

Aplicativo de monitoramento ambiental para os projetos demonstrativos Muda e PSA. O projeto inclui aplicativo Flutter, armazenamento local criptografado, fila de coleta offline e backend REST de referência.

## Situação da integração

- O modo padrão do aplicativo é a API REST (`USAR_MOCK=false`).
- O modo mock pode ser habilitado explicitamente para demonstrações sem servidor (`USAR_MOCK=true`).
- O backend incluído é funcional para desenvolvimento e homologação técnica, mas usa catálogos e relatórios demonstrativos. Não é a API institucional Muda/PSA.
- A integração institucional depende de documentação, credenciais, endpoints e ambiente fornecidos pelos responsáveis.

## Preparar o Flutter no Windows

Se o Flutter ainda não estiver instalado, execute `configurar_flutter.ps1` no PowerShell como usuário normal. O script prepara as dependências sem recriar/sobrescrever a pasta Android existente.

## Executar a API

Veja `backend/README.md`. No Windows, abra PowerShell na pasta `backend` e execute:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\iniciar_windows.ps1
```

Swagger: `http://localhost:8000/docs` — saúde: `http://localhost:8000/health`.

Contas demonstrativas (senha `123456`):

| Perfil | E-mail |
|---|---|
| Administrador | admin@monitora.com |
| Equipe técnica | tecnico@monitora.com |
| Empresa | empresa@monitora.com |

## Executar o aplicativo

Com o backend em execução, na raiz do projeto:

```bash
flutter pub get
flutter run --dart-define=API_URL=http://10.0.2.2:8000/v1
```

`10.0.2.2` é o endereço do computador host visto pelo emulador Android. Em aparelho físico, use o IP local do computador na mesma rede Wi-Fi:

```bash
flutter run --dart-define=API_URL=http://192.168.X.X:8000/v1
```

Para executar sem servidor, use `--dart-define=USAR_MOCK=true`.

## Gerar APK de debug

```bash
flutter build apk --debug --dart-define=API_URL=http://10.0.2.2:8000/v1
```

O APK deverá ser gerado em `build/app/outputs/flutter-apk/app-debug.apk`. Para distribuição, configure assinatura de release e HTTPS antes de gerar APK/AAB de produção.

## Requisitos atendidos no código

| Código | Implementação principal |
|---|---|
| AM-01 | Login JWT, perfis e filtragem de dados por perfil |
| AM-02 | Projetos, propriedades, áreas, etapas e documentos |
| AM-03 | Formulários dinâmicos e validação |
| AM-04 | Banco local, fila offline, sincronização e conflitos |
| AM-05 | GPS e fotos vinculados à coleta |
| AM-06 | Mapa, pontos, áreas e camadas/croquis |
| AM-07 | Histórico de análises e comparação com limites retornados pela API |
| AM-08 | Dashboards e indicadores por projeto |
| AM-09 | Download autenticado e compartilhamento de PDF e XLSX via API |
| AM-10 | Unidades modelo, quando o módulo está habilitado |
| AM-11 | Autoria, histórico e data de sincronização |
| AM-12 | Tratamento de rede, permissões e proteção de dados locais |

## Limitações e pendências externas

- Catálogos, análises, indicadores e relatórios da API incluída são dados demonstrativos, não dados oficiais.
- Limites ambientais precisam ser fornecidos e validados pela equipe técnica responsável.
- Para implantação pública, configure HTTPS, segredo JWT próprio, CORS restrito, política de privacidade, backups e infraestrutura de hospedagem.
- A geração/validação do APK e os testes em dispositivo precisam ser realizados em ambiente com Flutter/Android SDK e aparelho/emulador disponíveis.


## Aviso sobre os arquivos demonstrativos

Os PDFs/XLSX servidos pelo backend são arquivos válidos gerados para demonstrar o fluxo autenticado de consulta/compartilhamento. Seu conteúdo é demonstrativo e não representa relatório ambiental oficial.
