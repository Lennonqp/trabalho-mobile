"""API REST de referência do Monitora Campo (Projetos Muda e PSA).

Os dados de catálogo são demonstrativos. Registros, histórico, unidades e arquivos
são persistidos em SQLite/disco. Não representa a API institucional Muda/PSA.
"""
from __future__ import annotations

import json
import os
import re
import sqlite3
import uuid
import zipfile
from datetime import datetime, timedelta, timezone
from contextlib import contextmanager
from io import BytesIO
from pathlib import Path
from typing import Any
from xml.sax.saxutils import escape

import jwt
from dotenv import load_dotenv
from fastapi import BackgroundTasks, Depends, FastAPI, File, Header, HTTPException, Request, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

BASE = Path(__file__).resolve().parent
load_dotenv(BASE / ".env")
DB = Path(os.getenv("MONITORA_DB", str(BASE / "monitora.db")))
UPLOADS = Path(os.getenv("MONITORA_UPLOADS", str(BASE / "uploads"))).resolve()
UPLOADS.mkdir(parents=True, exist_ok=True)
APP_ENV = os.getenv("APP_ENV", "development").lower()
SECRET = os.getenv("JWT_SECRET", "dev-only-monitora-campo-secret-change-before-deploy")
if APP_ENV == "production" and (len(SECRET) < 32 or SECRET.startswith("dev-only") or "troque" in SECRET.lower()):
    raise RuntimeError("Defina JWT_SECRET forte (mínimo 32 caracteres) em produção.")
MAX_UPLOAD_BYTES = int(os.getenv("MAX_UPLOAD_BYTES", str(10 * 1024 * 1024)))
ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}

# Backup das coletas no Firebase (Firestore). É opcional: só liga se o arquivo da
# chave existir. Esse arquivo NUNCA pode ir para o GitHub (está no .gitignore).
FIREBASE_CHAVE = Path(os.getenv("FIREBASE_CHAVE", str(BASE / "firebase-chave.json")))
_firestore: Any = None

app = FastAPI(
    title="Monitora Campo API",
    version="1.1.0",
    description="API de referência para os projetos demonstrativos Muda e PSA.",
)
origins = [x.strip() for x in os.getenv("CORS_ORIGINS", "*").split(",") if x.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_methods=["GET", "POST", "PUT", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type", "Idempotency-Key"],
)
bearer = HTTPBearer(auto_error=False)

USERS = {
    "admin@monitora.com": {"id": "u1", "nome": "Carla Mendes", "email": "admin@monitora.com", "perfil": "administrador", "projetos": ["p1", "p2"], "senha": "123456"},
    "tecnico@monitora.com": {"id": "u2", "nome": "Rafael Souza", "email": "tecnico@monitora.com", "perfil": "tecnico", "projetos": ["p1", "p2"], "senha": "123456"},
    "empresa@monitora.com": {"id": "u3", "nome": "Águas do Vale S.A.", "email": "empresa@monitora.com", "perfil": "empresa", "projetos": ["p2"], "senha": "123456"},
}
PROJECTS = [
    {"id": "p1", "nome": "Muda Ribeirão Claro", "tipo": "muda", "descricao": "Recomposição de mata ciliar e áreas de preservação permanente.", "municipio": "Rio Claro - SP", "inicio": "2025-03-01", "fim_previsto": "2027-02-28", "nivel_acesso": "aberto", "etapas": [{"id": "e1", "nome": "Diagnóstico das propriedades", "inicio": "2025-03-01", "fim": "2025-06-30", "status": "concluida"}, {"id": "e2", "nome": "Isolamento e cercamento", "inicio": "2025-07-01", "fim": "2025-10-31", "status": "concluida"}, {"id": "e3", "nome": "Plantio das mudas", "inicio": "2025-11-01", "fim": "2026-03-31", "status": "concluida"}, {"id": "e4", "nome": "Manutenção e replantio", "inicio": "2026-04-01", "fim": "2026-12-31", "status": "em_andamento"}, {"id": "e5", "nome": "Monitoramento final", "inicio": "2027-01-01", "fim": "2027-02-28", "status": "pendente"}], "documentos": [{"id": "d1", "titulo": "Plano de trabalho", "tipo": "pdf", "nivel_acesso": "aberto"}, {"id": "d2", "titulo": "Termos de adesão", "tipo": "pdf", "nivel_acesso": "sigiloso"}]},
    {"id": "p2", "nome": "PSA Nascentes do Corumbataí", "tipo": "psa", "descricao": "Pagamento por serviços ambientais para proteção de nascentes.", "municipio": "Corumbataí - SP", "inicio": "2024-08-01", "fim_previsto": "2026-12-31", "nivel_acesso": "aberto", "etapas": [{"id": "e6", "nome": "Seleção das propriedades", "inicio": "2024-08-01", "fim": "2024-11-30", "status": "concluida"}, {"id": "e7", "nome": "Assinatura dos contratos", "inicio": "2024-12-01", "fim": "2025-03-31", "status": "concluida"}, {"id": "e8", "nome": "Monitoramento trimestral", "inicio": "2025-04-01", "fim": "2026-10-31", "status": "em_andamento"}, {"id": "e9", "nome": "Avaliação de resultados", "inicio": "2026-11-01", "fim": "2026-12-31", "status": "pendente"}], "documentos": [{"id": "d3", "titulo": "Edital do programa", "tipo": "pdf", "nivel_acesso": "aberto"}, {"id": "d4", "titulo": "Demonstrativo de pagamentos PSA", "tipo": "xlsx", "nivel_acesso": "sigiloso"}]},
]
PROPS = [{'id': 'pr1',
  'projeto_id': 'p1',
  'nome': 'Sítio Boa Vista',
  'proprietario': 'José Almeida',
  'latitude': -22.3985,
  'longitude': -47.5612,
  'area_ha': 24.5,
  'nivel_acesso': 'aberto'},
 {'id': 'pr2',
  'projeto_id': 'p1',
  'nome': 'Fazenda Santa Rita',
  'proprietario': 'Maria Oliveira',
  'latitude': -22.412,
  'longitude': -47.548,
  'area_ha': 86.0,
  'nivel_acesso': 'aberto'},
 {'id': 'pr3',
  'projeto_id': 'p2',
  'nome': 'Chácara Recanto',
  'proprietario': 'Antônio Lima',
  'latitude': -22.221,
  'longitude': -47.625,
  'area_ha': 12.3,
  'nivel_acesso': 'aberto'},
 {'id': 'pr4',
  'projeto_id': 'p2',
  'nome': 'Sítio São Pedro',
  'proprietario': 'Família Prado',
  'latitude': -22.235,
  'longitude': -47.609,
  'area_ha': 41.8,
  'nivel_acesso': 'sigiloso'}]
AREAS = [{'id': 'a1',
  'propriedade_id': 'pr1',
  'nome': 'APP do ribeirão',
  'tipo': 'Recomposição',
  'contorno': [[-22.397, -47.563], [-22.3972, -47.5595], [-22.3995, -47.5592], [-22.3993, -47.5628]]},
 {'id': 'a2',
  'propriedade_id': 'pr2',
  'nome': 'Faixa ciliar norte',
  'tipo': 'Recomposição',
  'contorno': [[-22.41, -47.55], [-22.4102, -47.546], [-22.4125, -47.5458], [-22.4123, -47.5498]]},
 {'id': 'a3',
  'propriedade_id': 'pr3',
  'nome': 'Nascente principal',
  'tipo': 'Proteção de nascente',
  'contorno': [[-22.22, -47.6262], [-22.2201, -47.624], [-22.2219, -47.6239], [-22.2218, -47.6261]]},
 {'id': 'a4',
  'propriedade_id': 'pr4',
  'nome': 'Nascente do brejo',
  'tipo': 'Proteção de nascente',
  'contorno': [[-22.234, -47.6105], [-22.2341, -47.6078], [-22.2362, -47.6077], [-22.2361, -47.6104]]}]
POINTS = [{'id': 'pt1',
  'projeto_id': 'p1',
  'propriedade_id': 'pr1',
  'codigo': 'RC-01',
  'descricao': 'Ribeirão, montante da APP',
  'latitude': -22.3975,
  'longitude': -47.5625,
  'tipo': 'agua'},
 {'id': 'pt2',
  'projeto_id': 'p1',
  'propriedade_id': 'pr2',
  'codigo': 'RC-02',
  'descricao': 'Ribeirão, jusante da fazenda',
  'latitude': -22.4118,
  'longitude': -47.5465,
  'tipo': 'agua'},
 {'id': 'pt3',
  'projeto_id': 'p1',
  'propriedade_id': 'pr1',
  'codigo': 'RC-V1',
  'descricao': 'Parcela de plantio 1',
  'latitude': -22.3988,
  'longitude': -47.5605,
  'tipo': 'vegetacao'},
 {'id': 'pt4',
  'projeto_id': 'p2',
  'propriedade_id': 'pr3',
  'codigo': 'NC-01',
  'descricao': "Olho d'água da nascente principal",
  'latitude': -22.2209,
  'longitude': -47.6251,
  'tipo': 'agua'},
 {'id': 'pt5',
  'projeto_id': 'p2',
  'propriedade_id': 'pr4',
  'codigo': 'NC-02',
  'descricao': 'Nascente do brejo',
  'latitude': -22.2352,
  'longitude': -47.6092,
  'tipo': 'agua'}]
LAYERS = {'p1': [{'id': 'c1',
         'nome': 'Limite da microbacia',
         'tipo': 'poligonos',
         'nivel_acesso': 'aberto',
         'poligonos': [[[-22.39, -47.575], [-22.39, -47.54], [-22.42, -47.538], [-22.422, -47.572]]]}],
 'p2': [{'id': 'c2',
         'nome': 'Bacia de contribuição',
         'tipo': 'poligonos',
         'nivel_acesso': 'aberto',
         'poligonos': [[[-22.212, -47.64], [-22.21, -47.598], [-22.245, -47.596], [-22.246, -47.638]]]},
        {'id': 'c3',
         'nome': 'Croqui das propriedades contratadas',
         'tipo': 'poligonos',
         'nivel_acesso': 'sigiloso',
         'poligonos': [[[-22.218, -47.63], [-22.218, -47.62], [-22.225, -47.62], [-22.225, -47.63]],
                       [[-22.231, -47.614], [-22.231, -47.604], [-22.239, -47.604], [-22.239, -47.614]]]}]}
FORMS = [{'id': 'f1',
  'titulo': 'Vistoria de recomposição florestal',
  'descricao': 'Acompanhamento das áreas plantadas.',
  'projetos': ['p1'],
  'exige_gps': True,
  'minimo_fotos': 1,
  'versao': 3,
  'campos': [{'chave': 'data_vistoria', 'rotulo': 'Data da vistoria', 'tipo': 'data', 'obrigatorio': True},
             {'chave': 'mudas_plantadas', 'rotulo': 'Mudas plantadas na parcela', 'tipo': 'inteiro', 'minimo': 0},
             {'chave': 'sobrevivencia',
              'rotulo': 'Taxa de sobrevivência',
              'tipo': 'numero',
              'obrigatorio': True,
              'minimo': 0,
              'maximo': 100,
              'unidade': '%'},
             {'chave': 'formigas', 'rotulo': 'Presença de formigas cortadeiras?', 'tipo': 'sim_nao'},
             {'chave': 'cercamento',
              'rotulo': 'Estado do cercamento',
              'tipo': 'selecao',
              'obrigatorio': True,
              'opcoes': ['Bom', 'Regular', 'Ruim', 'Inexistente']},
             {'chave': 'invasoras',
              'rotulo': 'Espécies invasoras observadas',
              'tipo': 'multipla',
              'opcoes': ['Braquiária', 'Leucena', 'Capim-colonião', 'Nenhuma']},
             {'chave': 'observacoes', 'rotulo': 'Observações', 'tipo': 'texto_longo'}]},
 {'id': 'f2',
  'titulo': 'Monitoramento de nascente',
  'descricao': 'Visita trimestral às nascentes contratadas.',
  'projetos': ['p2'],
  'exige_gps': True,
  'minimo_fotos': 1,
  'versao': 2,
  'campos': [{'chave': 'vazao', 'rotulo': 'Vazão estimada', 'tipo': 'numero', 'unidade': 'L/s', 'minimo': 0, 'obrigatorio': True},
             {'chave': 'cor_agua', 'rotulo': 'Aspecto da água', 'tipo': 'selecao', 'opcoes': ['Límpida', 'Levemente turva', 'Turva']},
             {'chave': 'cercada', 'rotulo': 'Nascente cercada?', 'tipo': 'sim_nao', 'obrigatorio': True},
             {'chave': 'acesso_gado', 'rotulo': 'Sinais de acesso de gado?', 'tipo': 'sim_nao'},
             {'chave': 'observacoes', 'rotulo': 'Observações', 'tipo': 'texto_longo'}]},
 {'id': 'f3',
  'titulo': 'Coleta de amostra de água',
  'descricao': 'Registro da coleta que vai para o laboratório.',
  'projetos': ['p1', 'p2'],
  'exige_gps': True,
  'minimo_fotos': 0,
  'versao': 1,
  'campos': [{'chave': 'frasco', 'rotulo': 'Código do frasco', 'tipo': 'texto', 'obrigatorio': True},
             {'chave': 'temperatura', 'rotulo': 'Temperatura da água', 'tipo': 'numero', 'unidade': '°C', 'minimo': -5, 'maximo': 60},
             {'chave': 'tempo', 'rotulo': 'Condição do tempo', 'tipo': 'selecao', 'opcoes': ['Sol', 'Nublado', 'Chuva nas últimas 24h']},
             {'chave': 'observacoes', 'rotulo': 'Observações', 'tipo': 'texto_longo'}]}]
INDICATORS = {'p1': {'resumo': {'planejadas': 48, 'realizadas': 37, 'pendentes': 11},
        'indicadores': [{'id': 'i1',
                         'projeto_id': 'p1',
                         'nome': 'Mudas plantadas',
                         'valor': 12450,
                         'meta': 20000,
                         'unidade': 'mudas',
                         'serie': [{'rotulo': 'Nov', 'valor': 2100},
                                   {'rotulo': 'Dez', 'valor': 5300},
                                   {'rotulo': 'Jan', 'valor': 8200},
                                   {'rotulo': 'Fev', 'valor': 10900},
                                   {'rotulo': 'Mar', 'valor': 12450}]},
                        {'id': 'i2',
                         'projeto_id': 'p1',
                         'nome': 'Área em recomposição',
                         'valor': 38.5,
                         'meta': 50,
                         'unidade': 'ha',
                         'serie': [{'rotulo': 'Nov', 'valor': 8},
                                   {'rotulo': 'Dez', 'valor': 17},
                                   {'rotulo': 'Jan', 'valor': 26},
                                   {'rotulo': 'Fev', 'valor': 33},
                                   {'rotulo': 'Mar', 'valor': 38.5}]},
                        {'id': 'i3',
                         'projeto_id': 'p1',
                         'nome': 'Sobrevivência média das mudas',
                         'valor': 87,
                         'meta': 85,
                         'unidade': '%',
                         'serie': [{'rotulo': 'Mai', 'valor': 92}, {'rotulo': 'Jul', 'valor': 89}, {'rotulo': 'Set', 'valor': 87}]}]},
 'p2': {'resumo': {'planejadas': 32, 'realizadas': 27, 'pendentes': 5},
        'indicadores': [{'id': 'i4',
                         'projeto_id': 'p2',
                         'nome': 'Nascentes protegidas',
                         'valor': 14,
                         'meta': 20,
                         'unidade': 'nascentes',
                         'serie': [{'rotulo': 'T1', 'valor': 6},
                                   {'rotulo': 'T2', 'valor': 9},
                                   {'rotulo': 'T3', 'valor': 12},
                                   {'rotulo': 'T4', 'valor': 14}]},
                        {'id': 'i5',
                         'projeto_id': 'p2',
                         'nome': 'Propriedades com contrato',
                         'valor': 9,
                         'meta': 12,
                         'unidade': 'propriedades',
                         'serie': []},
                        {'id': 'i6',
                         'projeto_id': 'p2',
                         'nome': 'Área conservada',
                         'valor': 112,
                         'meta': 150,
                         'unidade': 'ha',
                         'serie': [{'rotulo': 'T1', 'valor': 60},
                                   {'rotulo': 'T2', 'valor': 81},
                                   {'rotulo': 'T3', 'valor': 97},
                                   {'rotulo': 'T4', 'valor': 112}]}]}}
REPORTS = [
    {"id": "r1", "projeto_id": "p1", "titulo": "Relatório trimestral - Muda", "formato": "pdf", "gerado_em": "2026-10-05", "nivel_acesso": "aberto"},
    {"id": "r2", "projeto_id": "p1", "titulo": "Planilha de vistorias - Muda", "formato": "xlsx", "gerado_em": "2026-10-05", "nivel_acesso": "aberto"},
    {"id": "r3", "projeto_id": "p2", "titulo": "Relatório de qualidade da água", "formato": "pdf", "gerado_em": "2026-10-10", "nivel_acesso": "aberto"},
    {"id": "r4", "projeto_id": "p2", "titulo": "Demonstrativo de pagamentos PSA", "formato": "xlsx", "gerado_em": "2026-10-10", "nivel_acesso": "sigiloso"},
]
# Limites de referência (CONAMA 357/2005, classe 2). O app não guarda nenhum
# limite: ele só mostra o que a API manda junto com cada resultado.
LIMITES = {'pH': {'minimo': 6.0, 'maximo': 9.0, 'unidade': ''},
 'Oxigênio dissolvido': {'minimo': 5.0, 'maximo': None, 'unidade': 'mg/L'},
 'Turbidez': {'minimo': None, 'maximo': 100.0, 'unidade': 'UNT'},
 'DBO': {'minimo': None, 'maximo': 5.0, 'unidade': 'mg/L'},
 'Coliformes termotolerantes': {'minimo': None, 'maximo': 1000.0, 'unidade': 'NMP/100mL'},
 'Nitrato': {'minimo': None, 'maximo': 10.0, 'unidade': 'mg/L'}}
FONTE_LIMITES = "CONAMA 357/2005 - Classe 2"


def resultado_com_limite(parametro: str, valor: Any) -> dict[str, Any]:
    limite = LIMITES.get(parametro)
    item: dict[str, Any] = {"parametro": parametro, "valor": valor, "unidade": limite["unidade"] if limite else ""}
    if limite:
        item["limite"] = {"parametro": parametro, "minimo": limite["minimo"], "maximo": limite["maximo"], "fonte": FONTE_LIMITES}
    return item


ANALYSES = [{'id': 'an1',
  'ponto_coleta_id': 'pt1',
  'data_coleta': '2026-02-10',
  'laboratorio': 'Laboratório de Saneamento Regional',
  'resultados': [{'parametro': 'pH', 'valor': 6.8},
                 {'parametro': 'Oxigênio dissolvido', 'valor': 6.2},
                 {'parametro': 'Turbidez', 'valor': 45},
                 {'parametro': 'DBO', 'valor': 3.1},
                 {'parametro': 'Coliformes termotolerantes', 'valor': 820},
                 {'parametro': 'Nitrato', 'valor': 2.4}]},
 {'id': 'an2',
  'ponto_coleta_id': 'pt1',
  'data_coleta': '2026-05-12',
  'laboratorio': 'Laboratório de Saneamento Regional',
  'resultados': [{'parametro': 'pH', 'valor': 7.1},
                 {'parametro': 'Oxigênio dissolvido', 'valor': 5.8},
                 {'parametro': 'Turbidez', 'valor': 112},
                 {'parametro': 'DBO', 'valor': 4.2},
                 {'parametro': 'Coliformes termotolerantes', 'valor': 1350},
                 {'parametro': 'Nitrato', 'valor': 3.0}]},
 {'id': 'an3',
  'ponto_coleta_id': 'pt1',
  'data_coleta': '2026-08-18',
  'laboratorio': 'Laboratório de Saneamento Regional',
  'resultados': [{'parametro': 'pH', 'valor': 7.0},
                 {'parametro': 'Oxigênio dissolvido', 'valor': 6.5},
                 {'parametro': 'Turbidez', 'valor': 38},
                 {'parametro': 'DBO', 'valor': 2.7},
                 {'parametro': 'Coliformes termotolerantes', 'valor': 640},
                 {'parametro': 'Nitrato', 'valor': 2.1}]},
 {'id': 'an4',
  'ponto_coleta_id': 'pt2',
  'data_coleta': '2026-05-12',
  'laboratorio': 'Laboratório de Saneamento Regional',
  'resultados': [{'parametro': 'pH', 'valor': 6.4},
                 {'parametro': 'Oxigênio dissolvido', 'valor': 4.6},
                 {'parametro': 'Turbidez', 'valor': 88},
                 {'parametro': 'DBO', 'valor': 5.6},
                 {'parametro': 'Coliformes termotolerantes', 'valor': 980},
                 {'parametro': 'Nitrato', 'valor': 4.8}]},
 {'id': 'an5',
  'ponto_coleta_id': 'pt4',
  'data_coleta': '2026-04-03',
  'laboratorio': 'Laboratório de Saneamento Regional',
  'resultados': [{'parametro': 'pH', 'valor': 6.6},
                 {'parametro': 'Oxigênio dissolvido', 'valor': 7.4},
                 {'parametro': 'Turbidez', 'valor': 6},
                 {'parametro': 'DBO', 'valor': 1.2},
                 {'parametro': 'Coliformes termotolerantes', 'valor': 120},
                 {'parametro': 'Nitrato', 'valor': 0.9}]},
 {'id': 'an6',
  'ponto_coleta_id': 'pt4',
  'data_coleta': '2026-09-22',
  'laboratorio': 'Laboratório de Saneamento Regional',
  'resultados': [{'parametro': 'pH', 'valor': 6.7},
                 {'parametro': 'Oxigênio dissolvido', 'valor': 7.1},
                 {'parametro': 'Turbidez', 'valor': 9},
                 {'parametro': 'DBO', 'valor': 1.5},
                 {'parametro': 'Coliformes termotolerantes', 'valor': 210},
                 {'parametro': 'Nitrato', 'valor': 1.1}]},
 {'id': 'an7',
  'ponto_coleta_id': 'pt5',
  'data_coleta': '2026-09-22',
  'laboratorio': 'Laboratório de Saneamento Regional',
  'resultados': [{'parametro': 'pH', 'valor': 5.7},
                 {'parametro': 'Oxigênio dissolvido', 'valor': 6.0},
                 {'parametro': 'Turbidez', 'valor': 15},
                 {'parametro': 'DBO', 'valor': 2.0},
                 {'parametro': 'Coliformes termotolerantes', 'valor': 300},
                 {'parametro': 'Nitrato', 'valor': 1.4}]}]


def cliente_firebase():
    """Conecta no Firestore uma vez só. Devolve None se o backup estiver desligado."""
    global _firestore
    if _firestore is None:
        if not FIREBASE_CHAVE.is_file():
            _firestore = False
        else:
            try:
                import firebase_admin
                from firebase_admin import credentials, firestore
                if not firebase_admin._apps:
                    firebase_admin.initialize_app(credentials.Certificate(str(FIREBASE_CHAVE)))
                _firestore = firestore.client()
                print("[backup] Firebase ligado: as coletas serão copiadas para o Firestore.")
            except Exception as erro:
                print(f"[backup] Não foi possível ligar o Firebase: {erro}")
                _firestore = False
    return _firestore or None


def backup_registro(id_cliente: str, registro: dict[str, Any]) -> None:
    """Copia a coleta para a coleção registros_backup do Firestore.

    Roda em segundo plano depois da resposta. Se o Firebase falhar, a coleta
    continua salva no SQLite e o app não é afetado.
    """
    cliente = cliente_firebase()
    if not cliente:
        return
    try:
        cliente.collection("registros_backup").document(id_cliente).set(
            {**registro, "backup_em": now_iso()}
        )
    except Exception as erro:
        print(f"[backup] Falha ao copiar a coleta {id_cliente}: {erro}")


def semear_unidade_exemplo(c: sqlite3.Connection) -> None:
    """Cria a unidade modelo de exemplo na primeira vez que o banco é usado."""
    if not c.execute("SELECT 1 FROM unidades LIMIT 1").fetchone():
        exemplo = {
            "id": "um1", "projeto_id": "p1", "propriedade_id": "pr1", "nome": "UM Sítio Boa Vista",
            "praticas": ["Terraceamento", "Plantio em nível", "Cobertura morta"],
            "acompanhamentos": [{"data": "2026-06-15", "observacao": "Terraços em bom estado depois das chuvas.", "autor": "Rafael Souza"}],
            "indicadores": {"Perda de solo estimada (t/ha/ano)": 4.2, "Cobertura do solo (%)": 78},
        }
        c.execute("INSERT INTO unidades VALUES (?,?,?)", ("um1", "p1", json.dumps(exemplo, ensure_ascii=False)))


@contextmanager
def db():
    """Abre uma conexão por operação, confirma transações e sempre a fecha."""
    DB.parent.mkdir(parents=True, exist_ok=True)
    connection = sqlite3.connect(DB, timeout=20)
    connection.row_factory = sqlite3.Row
    try:
        connection.execute("PRAGMA foreign_keys=ON")
        connection.execute("PRAGMA journal_mode=WAL")
        connection.executescript("""
            CREATE TABLE IF NOT EXISTS registros (
                id_cliente TEXT PRIMARY KEY, id TEXT UNIQUE NOT NULL,
                payload TEXT NOT NULL, versao INTEGER NOT NULL,
                sincronizado_em TEXT NOT NULL, autor TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS historico (
                id INTEGER PRIMARY KEY AUTOINCREMENT, registro_id TEXT NOT NULL,
                data TEXT NOT NULL, autor TEXT NOT NULL, acao TEXT NOT NULL, detalhe TEXT
            );
            CREATE TABLE IF NOT EXISTS arquivos (
                chave TEXT PRIMARY KEY, nome TEXT NOT NULL, caminho TEXT NOT NULL, url TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS unidades (
                id TEXT PRIMARY KEY, projeto_id TEXT NOT NULL, payload TEXT NOT NULL
            );
        """)
        semear_unidade_exemplo(connection)
        yield connection
        connection.commit()
    except Exception:
        connection.rollback()
        raise
    finally:
        connection.close()


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def current_user(creds: HTTPAuthorizationCredentials | None = Depends(bearer)) -> dict[str, Any]:
    if not creds:
        raise HTTPException(401, "Token ausente")
    try:
        data = jwt.decode(creds.credentials, SECRET, algorithms=["HS256"])
    except jwt.PyJWTError:
        raise HTTPException(401, "Token inválido ou expirado")
    user = next((x for x in USERS.values() if x["id"] == data.get("sub")), None)
    if not user:
        raise HTTPException(401, "Usuário inválido")
    return user


def usuario_do_arquivo(
    creds: HTTPAuthorizationCredentials | None = Depends(bearer), token: str | None = None
) -> dict[str, Any]:
    """Para os arquivos aceita o token no cabeçalho ou em ?token= (abrir pelo navegador)."""
    if creds:
        return current_user(creds)
    if token:
        return current_user(HTTPAuthorizationCredentials(scheme="Bearer", credentials=token))
    raise HTTPException(401, "Token ausente")


def project_allowed(user: dict[str, Any], project_id: str | None) -> None:
    if not project_id:
        raise HTTPException(422, "projeto_id obrigatório")
    if user["perfil"] == "administrador" or project_id in user["projetos"]:
        return
    raise HTTPException(403, "Sem acesso ao projeto")


def visible(user: dict[str, Any], item: dict[str, Any]) -> bool:
    return item.get("nivel_acesso", "aberto") != "sigiloso" or user["perfil"] != "empresa"


def property_visible(user: dict[str, Any], property_id: str) -> bool:
    prop = next((p for p in PROPS if p["id"] == property_id), None)
    return bool(prop and visible(user, prop))


def project_data(project: dict[str, Any], user: dict[str, Any], base_url: str) -> dict[str, Any]:
    item = dict(project)
    item["documentos"] = [
        {**d, "url": f"{base_url}v1/documentos/{d['id']}/arquivo"}
        for d in project.get("documentos", []) if visible(user, d)
    ]
    return item


@app.exception_handler(HTTPException)
async def http_error_handler(request: Request, exc: HTTPException):
    if exc.status_code == 409 and isinstance(exc.detail, dict) and "servidor" in exc.detail:
        from fastapi.responses import JSONResponse
        return JSONResponse(status_code=409, content=exc.detail)
    from fastapi.responses import JSONResponse
    message = exc.detail if isinstance(exc.detail, str) else "Erro na solicitação"
    return JSONResponse(status_code=exc.status_code, content={"mensagem": message})


@app.on_event("startup")
def startup() -> None:
    with db():
        pass
    if not cliente_firebase():
        print("[backup] Firebase desligado (arquivo firebase-chave.json não encontrado).")


@app.get("/health")
def health():
    with db() as c:
        c.execute("SELECT 1").fetchone()
    return {"status": "ok", "servico": "monitora-campo-api", "versao": app.version, "backup_firebase": bool(cliente_firebase()), "timestamp": now_iso()}


@app.post("/v1/auth/login")
def login(body: dict[str, Any]):
    user = USERS.get(str(body.get("email", "")).strip().lower())
    if not user or body.get("senha") != user["senha"]:
        raise HTTPException(401, "E-mail ou senha inválidos")
    token = jwt.encode({"sub": user["id"], "iat": datetime.now(timezone.utc), "exp": datetime.now(timezone.utc) + timedelta(hours=int(os.getenv("TOKEN_HORAS", "168")))}, SECRET, algorithm="HS256")
    return {"token": token, "usuario": {k: v for k, v in user.items() if k != "senha"}}


@app.get("/v1/projetos")
def projects(request: Request, user=Depends(current_user)):
    return [project_data(p, user, str(request.base_url)) for p in PROJECTS if user["perfil"] == "administrador" or p["id"] in user["projetos"]]


@app.get("/v1/projetos/{pid}")
def project(pid: str, request: Request, user=Depends(current_user)):
    project_allowed(user, pid)
    item = next((p for p in PROJECTS if p["id"] == pid), None)
    if not item:
        raise HTTPException(404, "Projeto não encontrado")
    return project_data(item, user, str(request.base_url))


@app.get("/v1/projetos/{pid}/propriedades")
def properties(pid: str, user=Depends(current_user)):
    project_allowed(user, pid)
    return [p for p in PROPS if p["projeto_id"] == pid and visible(user, p)]


@app.get("/v1/propriedades/{propid}/areas")
def areas(propid: str, user=Depends(current_user)):
    prop = next((p for p in PROPS if p["id"] == propid), None)
    if not prop:
        raise HTTPException(404, "Propriedade não encontrada")
    project_allowed(user, prop["projeto_id"])
    if not visible(user, prop):
        raise HTTPException(404, "Propriedade não encontrada")
    return [a for a in AREAS if a["propriedade_id"] == propid]


@app.get("/v1/projetos/{pid}/pontos")
def points(pid: str, user=Depends(current_user)):
    project_allowed(user, pid)
    allowed = {p["id"] for p in PROPS if p["projeto_id"] == pid and visible(user, p)}
    return [p for p in POINTS if p["projeto_id"] == pid and p["propriedade_id"] in allowed]


@app.get("/v1/projetos/{pid}/camadas")
def layers(pid: str, user=Depends(current_user)):
    project_allowed(user, pid)
    return [layer for layer in LAYERS.get(pid, []) if visible(user, layer)]


@app.get("/v1/formularios")
def forms(user=Depends(current_user)):
    if user["perfil"] == "empresa":
        return []
    return [f for f in FORMS if any(pid in user["projetos"] or user["perfil"] == "administrador" for pid in f["projetos"])]


@app.get("/v1/pontos/{pointid}/analises")
def analyses(pointid: str, user=Depends(current_user)):
    point = next((p for p in POINTS if p["id"] == pointid), None)
    if not point:
        raise HTTPException(404, "Ponto não encontrado")
    project_allowed(user, point["projeto_id"])
    if not property_visible(user, point["propriedade_id"]):
        raise HTTPException(404, "Ponto não encontrado")
    exemplos = [
        {**a, "resultados": [resultado_com_limite(r["parametro"], r["valor"]) for r in a["resultados"]]}
        for a in ANALYSES if a["ponto_coleta_id"] == pointid
    ]
    return exemplos + analises_registradas(pointid)


def analises_registradas(pointid: str) -> list[dict[str, Any]]:
    """Análises lançadas pelo app ficam salvas como registros com formulario_id = analise_agua."""
    with db() as c:
        linhas = c.execute("SELECT payload FROM registros").fetchall()
    saida = []
    for linha in linhas:
        reg = json.loads(linha["payload"])
        if reg.get("formulario_id") != FORM_ANALISE or reg.get("ponto_coleta_id") != pointid:
            continue
        respostas = reg.get("respostas") or {}
        resultados = []
        for parametro, valor in respostas.items():
            if parametro in LIMITES and valor not in (None, ""):
                resultados.append(resultado_com_limite(parametro, float(str(valor).replace(",", "."))))
        saida.append({
            "id": reg["id"],
            "ponto_coleta_id": pointid,
            "data_coleta": respostas.get("data_coleta") or str(reg.get("coletado_em", ""))[:10],
            "laboratorio": respostas.get("laboratorio") or "",
            "resultados": resultados,
        })
    return saida


@app.get("/v1/projetos/{pid}/indicadores")
def indicators(pid: str, user=Depends(current_user)):
    project_allowed(user, pid)
    return INDICATORS.get(pid, {"resumo": {}, "indicadores": []})


@app.get("/v1/projetos/{pid}/relatorios")
def reports(pid: str, request: Request, user=Depends(current_user)):
    project_allowed(user, pid)
    return [{**r, "url": f"{request.base_url}v1/relatorios/{r['id']}/arquivo"} for r in REPORTS if r["projeto_id"] == pid and visible(user, r)]


@app.get("/v1/modulos")
def modules(user=Depends(current_user)):
    return {"unidades_modelo": True}


@app.get("/v1/projetos/{pid}/unidades-modelo")
def units(pid: str, user=Depends(current_user)):
    project_allowed(user, pid)
    with db() as c:
        rows = c.execute("SELECT payload FROM unidades WHERE projeto_id=?", (pid,)).fetchall()
    result = [json.loads(row["payload"]) for row in rows]
    return [item for item in result if property_visible(user, item.get("propriedade_id", ""))]


@app.post("/v1/unidades-modelo")
def create_unit(body: dict[str, Any], user=Depends(current_user)):
    if user["perfil"] == "empresa":
        raise HTTPException(403, "Perfil sem permissão de escrita")
    pid = body.get("projeto_id")
    project_allowed(user, pid)
    prop_id = body.get("propriedade_id")
    prop = next((p for p in PROPS if p["id"] == prop_id and p["projeto_id"] == pid), None)
    if not prop:
        raise HTTPException(422, "propriedade_id inválido para o projeto")
    item = {**body, "id": "um_" + uuid.uuid4().hex[:12], "acompanhamentos": [], "indicadores": {}, "criado_em": now_iso(), "autor": user["nome"]}
    with db() as c:
        c.execute("INSERT INTO unidades VALUES (?,?,?)", (item["id"], pid, json.dumps(item, ensure_ascii=False)))
    return item


@app.post("/v1/unidades-modelo/{uid}/acompanhamentos")
def add_followup(uid: str, body: dict[str, Any], user=Depends(current_user)):
    if user["perfil"] == "empresa":
        raise HTTPException(403, "Perfil sem permissão de escrita")
    with db() as c:
        row = c.execute("SELECT payload FROM unidades WHERE id=?", (uid,)).fetchone()
        if not row:
            raise HTTPException(404, "Unidade não encontrada")
        item = json.loads(row["payload"])
        project_allowed(user, item["projeto_id"])
        event = {"data": now_iso(), "observacao": str(body.get("observacao", ""))[:4000], "autor": user["nome"]}
        item.setdefault("acompanhamentos", []).append(event)
        c.execute("UPDATE unidades SET payload=? WHERE id=?", (json.dumps(item, ensure_ascii=False), uid))
    return event


@app.post("/v1/arquivos")
async def upload(request: Request, arquivo: UploadFile = File(...), key: str | None = Header(default=None, alias="Idempotency-Key"), user=Depends(current_user)):
    if not key or len(key) > 200:
        raise HTTPException(400, "Idempotency-Key obrigatório e limitado a 200 caracteres")
    ext = Path(arquivo.filename or "foto.jpg").suffix.lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(415, "Formato de imagem não permitido (use JPG, PNG ou WEBP)")
    content = await arquivo.read(MAX_UPLOAD_BYTES + 1)
    if not content:
        raise HTTPException(400, "Arquivo vazio")
    if len(content) > MAX_UPLOAD_BYTES:
        raise HTTPException(413, f"Arquivo excede {MAX_UPLOAD_BYTES // (1024 * 1024)} MB")
    assinatura_valida = (
        (ext in {".jpg", ".jpeg"} and content.startswith(b"\xff\xd8\xff"))
        or (ext == ".png" and content.startswith(b"\x89PNG\r\n\x1a\n"))
        or (ext == ".webp" and len(content) >= 12 and content[:4] == b"RIFF" and content[8:12] == b"WEBP")
    )
    if not assinatura_valida:
        raise HTTPException(415, "O conteúdo enviado não corresponde a uma imagem JPG, PNG ou WEBP válida")
    with db() as c:
        old = c.execute("SELECT url FROM arquivos WHERE chave=?", (key,)).fetchone()
        if old:
            return {"url": old["url"]}
        name = f"{uuid.uuid4().hex}{ext}"
        target = (UPLOADS / name).resolve()
        if target.parent != UPLOADS:
            raise HTTPException(400, "Nome de arquivo inválido")
        target.write_bytes(content)
        url = f"{request.base_url}v1/arquivos/{name}"
        c.execute("INSERT INTO arquivos VALUES (?,?,?,?)", (key, arquivo.filename or name, str(target), url))
    return {"url": url}


@app.get("/v1/arquivos/{name}")
def get_file(name: str, user=Depends(usuario_do_arquivo)):
    if user["perfil"] == "empresa":
        raise HTTPException(403, "Perfil sem permissão para acessar arquivos de coleta")
    if not re.fullmatch(r"[a-f0-9]{32}\.(jpg|jpeg|png|webp)", name):
        raise HTTPException(404, "Arquivo não encontrado")
    path = (UPLOADS / name).resolve()
    if path.parent != UPLOADS or not path.is_file():
        raise HTTPException(404, "Arquivo não encontrado")
    return FileResponse(path)


FORM_ANALISE = "analise_agua"


def validar_analise(body: dict[str, Any]) -> None:
    """Resultado de análise de água lançado pelo app (laudo do laboratório)."""
    point = next((p for p in POINTS if p["id"] == body.get("ponto_coleta_id") and p["projeto_id"] == body.get("projeto_id")), None)
    if not point or point["tipo"] != "agua":
        raise HTTPException(422, "A análise precisa de um ponto de coleta de água do projeto")
    respostas = body.get("respostas") or {}
    if not respostas.get("data_coleta"):
        raise HTTPException(422, "Campo obrigatório: Data da coleta da amostra")
    for parametro in LIMITES:
        valor = respostas.get(parametro)
        if valor in (None, ""):
            continue
        try:
            numero = float(str(valor).replace(",", "."))
        except ValueError:
            raise HTTPException(422, f"Valor numérico inválido: {parametro}")
        if numero < 0:
            raise HTTPException(422, f"Valor abaixo do mínimo: {parametro}")


def validate_record(body: dict[str, Any], user: dict[str, Any]) -> None:
    pid = body.get("projeto_id")
    project_allowed(user, pid)
    if body.get("formulario_id") == FORM_ANALISE:
        validar_analise(body)
        return
    form = next((f for f in FORMS if f["id"] == body.get("formulario_id")), None)
    if not form or pid not in form["projetos"]:
        raise HTTPException(422, "Formulário não pertence ao projeto informado")
    if form.get("exige_gps") and (body.get("latitude") is None or body.get("longitude") is None):
        raise HTTPException(422, "Este formulário exige coordenadas GPS")
    photos = body.get("fotos") or []
    if len(photos) < int(form.get("minimo_fotos", 0)):
        raise HTTPException(422, f"Este formulário exige ao menos {form['minimo_fotos']} foto(s)")
    point_id = body.get("ponto_coleta_id")
    if point_id:
        point = next((p for p in POINTS if p["id"] == point_id and p["projeto_id"] == pid), None)
        if not point or not property_visible(user, point["propriedade_id"]):
            raise HTTPException(422, "Ponto de coleta inválido para o projeto/perfil")
    answers = body.get("respostas") or {}
    for field in form["campos"]:
        value = answers.get(field["chave"])
        if field.get("obrigatorio") and (value is None or value == "" or value == []):
            raise HTTPException(422, f"Campo obrigatório: {field['rotulo']}")
        if value is not None and field.get("tipo") in ("numero", "inteiro"):
            try:
                number = float(value)
            except (TypeError, ValueError):
                raise HTTPException(422, f"Valor numérico inválido: {field['rotulo']}")
            if "minimo" in field and number < field["minimo"]:
                raise HTTPException(422, f"Valor abaixo do mínimo: {field['rotulo']}")
            if "maximo" in field and number > field["maximo"]:
                raise HTTPException(422, f"Valor acima do máximo: {field['rotulo']}")


@app.post("/v1/registros")
def save_record(body: dict[str, Any], tarefas: BackgroundTasks, user=Depends(current_user)):
    if user["perfil"] == "empresa":
        raise HTTPException(403, "Perfil sem permissão de coleta")
    validate_record(body, user)
    client_id = str(body.get("id_cliente") or "")
    if not client_id or len(client_id) > 120:
        raise HTTPException(422, "id_cliente obrigatório e limitado a 120 caracteres")
    now = now_iso()
    with db() as c:
        old = c.execute("SELECT * FROM registros WHERE id_cliente=?", (client_id,)).fetchone()
        if old:
            payload = json.loads(old["payload"])
            base = int(body.get("versao_base") or 0)
            # Reenvio idêntico após timeout deve devolver o registro existente,
            # mesmo que o app ainda não tenha recebido a versão confirmada.
            campos_idempotentes = ("formulario_id", "projeto_id", "ponto_coleta_id", "respostas", "latitude", "longitude", "precisao_m", "fotos", "coletado_em")
            repeticao_identica = all(body.get(k) == payload.get(k) for k in campos_idempotentes)
            if repeticao_identica:
                return {**payload, "id": old["id"], "versao": old["versao"], "sincronizado_em": old["sincronizado_em"]}
            if base < old["versao"]:
                raise HTTPException(409, detail={"servidor": {**payload, "id": old["id"], "versao": old["versao"], "sincronizado_em": old["sincronizado_em"]}})
            version, record_id, action = old["versao"] + 1, old["id"], "Editado"
        else:
            version, record_id, action = 1, "reg_" + uuid.uuid4().hex[:12], "Criado"
        payload = {**body, "id": record_id, "versao": version, "sincronizado_em": now, "autor": user["nome"]}
        c.execute("INSERT OR REPLACE INTO registros VALUES (?,?,?,?,?,?)", (client_id, record_id, json.dumps(payload, ensure_ascii=False), version, now, user["nome"]))
        c.execute("INSERT INTO historico(registro_id,data,autor,acao,detalhe) VALUES(?,?,?,?,?)", (record_id, now, user["nome"], action, f"Coleta {client_id}"))
    # só copia para o Firebase depois que a coleta foi salva no SQLite
    tarefas.add_task(backup_registro, client_id, payload)
    return payload


@app.get("/v1/registros/{rid}/historico")
def history(rid: str, user=Depends(current_user)):
    with db() as c:
        row = c.execute("SELECT payload FROM registros WHERE id=?", (rid,)).fetchone()
        if not row:
            raise HTTPException(404, "Registro não encontrado")
        payload = json.loads(row["payload"])
        project_allowed(user, payload.get("projeto_id"))
        point_id = payload.get("ponto_coleta_id")
        point = next((p for p in POINTS if p["id"] == point_id), None)
        if point and not property_visible(user, point["propriedade_id"]):
            raise HTTPException(404, "Registro não encontrado")
        return [dict(x) for x in c.execute("SELECT data,autor,acao,detalhe FROM historico WHERE registro_id=? ORDER BY id", (rid,))]


def pdf_bytes(title: str, rows: list[str]) -> bytes:
    """Gera um PDF simples e válido sem dependência externa."""
    lines = [title, "Monitora Campo - Relatorio demonstrativo", *rows]
    def pdf_text(s: str) -> str:
        raw = s.encode("cp1252", errors="replace").decode("cp1252")
        return raw.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")
    commands = ["BT", "/F1 12 Tf", "50 790 Td"]
    for i, line in enumerate(lines):
        if i:
            commands.append("0 -22 Td")
        commands.append(f"({pdf_text(line[:110])}) Tj")
    commands.append("ET")
    stream = "\n".join(commands).encode("cp1252", errors="replace")
    objects = [b"<< /Type /Catalog /Pages 2 0 R >>", b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>", b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>", b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>", b"<< /Length " + str(len(stream)).encode() + b" >>\nstream\n" + stream + b"\nendstream"]
    out = BytesIO(); out.write(b"%PDF-1.4\n")
    offsets = [0]
    for i, obj in enumerate(objects, 1):
        offsets.append(out.tell()); out.write(f"{i} 0 obj\n".encode()); out.write(obj); out.write(b"\nendobj\n")
    xref = out.tell(); out.write(f"xref\n0 {len(offsets)}\n0000000000 65535 f \n".encode())
    for off in offsets[1:]: out.write(f"{off:010d} 00000 n \n".encode())
    out.write(f"trailer\n<< /Size {len(offsets)} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF".encode())
    return out.getvalue()


def xlsx_bytes(title: str, rows: list[list[str]]) -> bytes:
    """Gera uma planilha XLSX mínima (OOXML) usando apenas a biblioteca padrão."""
    all_rows = [[title], ["Projeto", "Informação"], *rows]
    def col(n: int) -> str:
        result = ""
        while n:
            n, rem = divmod(n - 1, 26); result = chr(65 + rem) + result
        return result
    sheet_rows = []
    for ri, row in enumerate(all_rows, 1):
        cells = []
        for ci, value in enumerate(row, 1):
            ref = f"{col(ci)}{ri}"
            cells.append(f'<c r="{ref}" t="inlineStr"><is><t>{escape(str(value))}</t></is></c>')
        sheet_rows.append(f'<row r="{ri}">{"".join(cells)}</row>')
    sheet = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
             '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>'
             + "".join(sheet_rows) + "</sheetData></worksheet>")
    files = {
        "[Content_Types].xml": '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>',
        "_rels/.rels": '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>',
        "xl/workbook.xml": '<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Dados" sheetId="1" r:id="rId1"/></sheets></workbook>',
        "xl/_rels/workbook.xml.rels": '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>',
        "xl/worksheets/sheet1.xml": sheet,
    }
    out = BytesIO()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as archive:
        for name, content in files.items(): archive.writestr(name, content)
    return out.getvalue()


@app.get("/v1/relatorios/{report_id}/arquivo")
def report_file(report_id: str, user=Depends(usuario_do_arquivo)):
    report = next((r for r in REPORTS if r["id"] == report_id), None)
    if not report:
        raise HTTPException(404, "Relatório não encontrado")
    project_allowed(user, report["projeto_id"])
    if not visible(user, report):
        raise HTTPException(404, "Relatório não encontrado")
    project_name = next(p["nome"] for p in PROJECTS if p["id"] == report["projeto_id"])
    if report["formato"] == "xlsx":
        content = xlsx_bytes(report["titulo"], [[project_name, "Relatório demonstrativo"], ["Gerado em", report["gerado_em"]]])
        return Response(content, media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", headers={"Content-Disposition": f'attachment; filename="{report_id}.xlsx"'})
    content = pdf_bytes(report["titulo"], [f"Projeto: {project_name}", f"Gerado em: {report['gerado_em']}", "Conteudo demonstrativo para homologacao da API."])
    return Response(content, media_type="application/pdf", headers={"Content-Disposition": f'inline; filename="{report_id}.pdf"'})


@app.get("/v1/documentos/{document_id}/arquivo")
def document_file(document_id: str, user=Depends(usuario_do_arquivo)):
    document = next((d for p in PROJECTS for d in p["documentos"] if d["id"] == document_id), None)
    if not document or not visible(user, document):
        raise HTTPException(404, "Documento não encontrado")
    project_id = next(p["id"] for p in PROJECTS if any(d["id"] == document_id for d in p["documentos"]))
    project_allowed(user, project_id)
    if document.get("tipo") == "xlsx":
        content = xlsx_bytes(document["titulo"], [["Documento", "Conteúdo demonstrativo"], ["Acesso", "Conforme perfil autenticado"]])
        return Response(content, media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", headers={"Content-Disposition": f'attachment; filename="{document_id}.xlsx"'})
    return Response(pdf_bytes(document["titulo"], ["Documento demonstrativo para homologacao."]), media_type="application/pdf", headers={"Content-Disposition": f'inline; filename="{document_id}.pdf"'})
