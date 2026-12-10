$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not (Test-Path '.venv')) { python -m venv .venv }
if (-not (Test-Path '.env')) { Copy-Item '.env.example' '.env' }
& .\.venv\Scripts\python.exe -m pip install --upgrade pip
& .\.venv\Scripts\python.exe -m pip install -r requirements.txt
Write-Host 'API Monitora Campo iniciando em http://localhost:8000'
Write-Host 'Documentacao Swagger: http://localhost:8000/docs'
& .\.venv\Scripts\python.exe -m uvicorn app:app --host 0.0.0.0 --port 8000
