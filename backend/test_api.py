"""Testes automatizados para execução posterior (não executados nesta revisão)."""
import os
import tempfile

from fastapi.testclient import TestClient

_tmp = tempfile.mkdtemp()
os.environ["MONITORA_DB"] = _tmp + "/test.db"
os.environ["MONITORA_UPLOADS"] = _tmp + "/uploads"
from app import app  # noqa: E402

client = TestClient(app)


def token(email="tecnico@monitora.com"):
    response = client.post("/v1/auth/login", json={"email": email, "senha": "123456"})
    assert response.status_code == 200
    return response.json()["token"]


def valid_record(client_id="client-test-1"):
    return {
        "id_cliente": client_id,
        "projeto_id": "p1",
        "formulario_id": "f1",
        "respostas": {"data_vistoria": "2026-12-09", "sobrevivencia": 90, "cercamento": "Bom"},
        "latitude": -22.3975,
        "longitude": -47.5625,
        "precisao_m": 5,
        "fotos": [{"url": "https://exemplo.invalid/foto.jpg"}],
        "versao_base": 0,
    }


def test_health_login_and_project_permissions():
    assert client.get("/health").json()["status"] == "ok"
    headers = {"Authorization": f"Bearer {token()}"}
    assert len(client.get("/v1/projetos", headers=headers).json()) == 2
    company = {"Authorization": f"Bearer {token('empresa@monitora.com')}"}
    assert len(client.get("/v1/projetos", headers=company).json()) == 1
    properties = client.get("/v1/projetos/p2/propriedades", headers=company).json()
    assert all(p["nivel_acesso"] == "aberto" for p in properties)


def test_map_layers_filter_sigilo():
    company = {"Authorization": f"Bearer {token('empresa@monitora.com')}"}
    layers = client.get("/v1/projetos/p2/camadas", headers=company).json()
    assert layers and all(layer["nivel_acesso"] == "aberto" for layer in layers)


def test_record_idempotency_and_history():
    headers = {"Authorization": f"Bearer {token()}"}
    body = valid_record()
    first = client.post("/v1/registros", json=body, headers=headers)
    second = client.post("/v1/registros", json=body, headers=headers)
    assert first.status_code == 200 and second.status_code == 200
    assert first.json()["id"] == second.json()["id"]
    history = client.get(f"/v1/registros/{first.json()['id']}/historico", headers=headers)
    assert history.status_code == 200 and len(history.json()) == 1


def test_company_cannot_collect():
    headers = {"Authorization": f"Bearer {token('empresa@monitora.com')}"}
    response = client.post("/v1/registros", json=valid_record("company-blocked"), headers=headers)
    assert response.status_code == 403


def test_conflict_contract_and_file_upload_idempotency():
    headers = {"Authorization": f"Bearer {token()}"}
    body = valid_record("client-conflict-1")
    first = client.post("/v1/registros", json=body, headers=headers).json()
    updated = {**body, "respostas": {"data_vistoria": "2026-12-09", "sobrevivencia": 81, "cercamento": "Bom"}, "versao_base": 1}
    assert client.post("/v1/registros", json=updated, headers=headers).status_code == 200
    stale = {**body, "respostas": {"data_vistoria": "2026-12-09", "sobrevivencia": 82, "cercamento": "Bom"}, "versao_base": 1}
    conflict = client.post("/v1/registros", json=stale, headers=headers)
    assert conflict.status_code == 409 and "servidor" in conflict.json()

    jpeg = b"\xff\xd8\xff\xe0" + b"demo-image-bytes"
    upload_headers = {**headers, "Idempotency-Key": "foto-idempotente-1"}
    file1 = client.post("/v1/arquivos", headers=upload_headers, files={"arquivo": ("foto.jpg", jpeg, "image/jpeg")})
    file2 = client.post("/v1/arquivos", headers=upload_headers, files={"arquivo": ("foto.jpg", jpeg, "image/jpeg")})
    assert file1.status_code == 200 and file1.json()["url"] == file2.json()["url"]


def test_report_downloads_are_real_files():
    headers = {"Authorization": f"Bearer {token()}"}
    reports = client.get("/v1/projetos/p1/relatorios", headers=headers).json()
    assert reports
    pdf = client.get(reports[0]["url"], headers=headers)
    assert pdf.status_code == 200 and pdf.content.startswith(b"%PDF-")


def test_backup_firebase_recebe_copia_da_coleta(monkeypatch):
    import app as modulo

    salvos = {}

    class Documento:
        def __init__(self, nome):
            self.nome = nome

        def set(self, dados):
            salvos[self.nome] = dados

    class Colecao:
        def document(self, nome):
            return Documento(nome)

    class ClienteFalso:
        def collection(self, nome):
            assert nome == "registros_backup"
            return Colecao()

    monkeypatch.setattr(modulo, "cliente_firebase", lambda: ClienteFalso())
    headers = {"Authorization": f"Bearer {token()}"}
    resposta = client.post("/v1/registros", json=valid_record("client-backup-1"), headers=headers)
    assert resposta.status_code == 200
    assert salvos["client-backup-1"]["id"] == resposta.json()["id"]
    assert "backup_em" in salvos["client-backup-1"]


def test_analise_de_agua_registrada_pelo_app_aparece_no_ponto():
    headers = {"Authorization": f"Bearer {token()}"}
    antes = client.get("/v1/pontos/pt1/analises", headers=headers).json()
    assert len(antes) == 3
    assert antes[0]["resultados"][0]["limite"]["fonte"].startswith("CONAMA")
    registro = {
        "id_cliente": "client-analise-1",
        "projeto_id": "p1",
        "formulario_id": "analise_agua",
        "ponto_coleta_id": "pt1",
        "respostas": {"data_coleta": "2026-12-01", "laboratorio": "Lab X", "pH": 7.3, "Turbidez": "120"},
        "latitude": None,
        "longitude": None,
        "fotos": [],
        "versao_base": 0,
    }
    assert client.post("/v1/registros", json=registro, headers=headers).status_code == 200
    depois = client.get("/v1/pontos/pt1/analises", headers=headers).json()
    nova = next(a for a in depois if a["data_coleta"] == "2026-12-01")
    turbidez = next(r for r in nova["resultados"] if r["parametro"] == "Turbidez")
    assert turbidez["valor"] == 120 and turbidez["limite"]["maximo"] == 100


def test_arquivo_abre_com_token_na_url_e_unidade_de_exemplo():
    t = token()
    assert client.get(f"/v1/relatorios/r1/arquivo?token={t}").status_code == 200
    assert client.get("/v1/relatorios/r1/arquivo").status_code == 401
    unidades = client.get("/v1/projetos/p1/unidades-modelo", headers={"Authorization": f"Bearer {t}"}).json()
    assert any(u["nome"] == "UM Sítio Boa Vista" for u in unidades)
