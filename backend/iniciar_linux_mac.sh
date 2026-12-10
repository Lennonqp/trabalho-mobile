#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
[ -d .venv ] || python3 -m venv .venv
[ -f .env ] || cp .env.example .env
.venv/bin/python -m pip install --upgrade pip
.venv/bin/python -m pip install -r requirements.txt
echo 'API Monitora Campo: http://localhost:8000'
echo 'Swagger: http://localhost:8000/docs'
.venv/bin/python -m uvicorn app:app --host 0.0.0.0 --port 8000
