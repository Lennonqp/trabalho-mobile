# API REST — Monitora Campo

Backend de referência para desenvolvimento/homologação do aplicativo Android. Inclui JWT, perfis e permissões, projetos, propriedades, áreas, pontos, camadas cartográficas, formulários, análises de água, indicadores, relatórios demonstrativos, upload de fotos, sincronização idempotente, conflitos e histórico.

**Limite importante:** os catálogos Muda/PSA e os relatórios incluídos são dados fictícios/demonstrativos. A API não é a plataforma institucional nem substitui credenciais, contratos e validações fornecidos pelos responsáveis. Os limites de qualidade da água são exemplos e precisam ser validados pela equipe ambiental antes de uso operacional.

## Início rápido — Windows

No PowerShell, dentro desta pasta:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\iniciar_windows.ps1
```

Ou manualmente:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn app:app --host 0.0.0.0 --port 8000
```

## Início rápido — Linux/macOS

```bash
./iniciar_linux_mac.sh
```

## Endereços

- Saúde: `http://localhost:8000/health`
- Swagger/OpenAPI: `http://localhost:8000/docs`
- Android Emulator: `http://10.0.2.2:8000/v1`
- Celular físico: `http://IP-DO-COMPUTADOR:8000/v1` (mesma rede Wi-Fi)

## Usuários demonstrativos

Senha de todas as contas: `123456`.

| Perfil | E-mail | Acesso |
|---|---|---|
| Administrador | admin@monitora.com | Projetos Muda e PSA; dados abertos e sigilosos |
| Equipe técnica | tecnico@monitora.com | Projetos autorizados; formulários e coletas |
| Empresa | empresa@monitora.com | Projeto PSA e somente dados abertos; sem coleta |

## Conectar o Flutter

A API REST é o modo padrão do app. Inicie o backend antes de abrir o aplicativo:

```bash
flutter pub get
flutter run --dart-define=API_URL=http://10.0.2.2:8000/v1
```

No celular físico, substitua `10.0.2.2` pelo IP local do computador. Para usar a API demonstrativa isolada, sem backend, execute com `--dart-define=USAR_MOCK=true`.

## Configuração

O script de inicialização cria `.env` a partir de `.env.example` na primeira execução. Edite esse arquivo para configurar as variáveis:

- `APP_ENV`: use `production` na implantação.
- `JWT_SECRET`: segredo aleatório com pelo menos 32 caracteres; obrigatório em produção.
- `MONITORA_DB`: caminho do SQLite (padrão `backend/monitora.db`).
- `MONITORA_UPLOADS`: diretório de fotos (padrão `backend/uploads/`).
- `MAX_UPLOAD_BYTES`: limite por arquivo (padrão 10 MiB).
- `CORS_ORIGINS`: origens permitidas, separadas por vírgula. Restrinja em produção.

As credenciais e a chave padrão são exclusivamente para demonstração. Não publique o backend com essas credenciais.

## Endpoints principais

| Método | Rota | Função |
|---|---|---|
| POST | `/v1/auth/login` | Login e JWT |
| GET | `/v1/projetos` | Projetos autorizados |
| GET | `/v1/projetos/{id}` | Projeto, etapas e documentos autorizados |
| GET | `/v1/projetos/{id}/propriedades` | Propriedades por projeto |
| GET | `/v1/propriedades/{id}/areas` | Áreas e contornos |
| GET | `/v1/projetos/{id}/pontos` | Pontos de coleta |
| GET | `/v1/projetos/{id}/camadas` | Croquis/camadas do mapa |
| GET | `/v1/formularios` | Formulários configurados |
| GET | `/v1/pontos/{id}/analises` | Análises de água e limites de referência |
| GET | `/v1/projetos/{id}/indicadores` | Indicadores e metas |
| GET | `/v1/projetos/{id}/relatorios` | Relatórios disponíveis |
| GET | `/v1/relatorios/{id}/arquivo` | Download autenticado PDF/XLSX demonstrativo |
| POST | `/v1/arquivos` | Upload autenticado de foto com `Idempotency-Key` |
| GET | `/v1/arquivos/{nome}` | Download autenticado de foto |
| POST | `/v1/registros` | Sincronização idempotente de coleta |
| GET | `/v1/registros/{id}/historico` | Histórico de alterações |
| GET | `/v1/modulos` | Módulos habilitados |
| GET/POST | `/v1/projetos/{id}/unidades-modelo`, `/v1/unidades-modelo` | Unidades modelo |

Todas as rotas `/v1` exceto login exigem `Authorization: Bearer <token>`. Upload exige `Idempotency-Key`. A API retorna HTTP 409 com a versão do servidor em caso de conflito.

## Persistência e segurança

Registros, histórico, unidades modelo e metadados de arquivos são persistidos em SQLite. Os arquivos enviados ficam em `MONITORA_UPLOADS`. Upload aceita JPG/JPEG/PNG/WEBP e tem limite configurável. Em produção, use HTTPS, segredo JWT forte, CORS restrito, backups, controle de acesso à máquina/volume e armazenamento de arquivos adequado.
