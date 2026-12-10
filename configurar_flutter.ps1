# Instala o Flutter (se ainda nao existir), coloca no PATH e prepara as dependências do projeto.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$projeto = $PSScriptRoot
$destino = Join-Path $env:USERPROFILE 'flutter'
$bin = Join-Path $destino 'bin'

function Passo($texto) {
    Write-Host ''
    Write-Host "==> $texto" -ForegroundColor Green
}

try {
    if (-not (Test-Path (Join-Path $bin 'flutter.bat'))) {
        Passo 'Baixando o Flutter (cerca de 1 GB, pode demorar alguns minutos)...'
        $base = 'https://storage.googleapis.com/flutter_infra_release/releases'
        $info = Invoke-RestMethod "$base/releases_windows.json"
        $hash = $info.current_release.stable
        $versao = $info.releases | Where-Object { $_.hash -eq $hash -and $_.channel -eq 'stable' } | Select-Object -First 1
        Write-Host "Versão: $($versao.version)"
        $zip = Join-Path $env:TEMP 'flutter_sdk.zip'
        try {
            Start-BitsTransfer -Source "$base/$($versao.archive)" -Destination $zip -DisplayName 'Flutter SDK'
        } catch {
            Invoke-WebRequest "$base/$($versao.archive)" -OutFile $zip -UseBasicParsing
        }

        Passo "Descompactando em $destino ..."
        tar -xf $zip -C $env:USERPROFILE
        Remove-Item $zip
    } else {
        Passo "O Flutter já está instalado em $destino"
    }

    Passo 'Adicionando o Flutter ao PATH...'
    $pathUsuario = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $pathUsuario) { $pathUsuario = '' }
    if ($pathUsuario -notlike "*$bin*") {
        $novo = ($pathUsuario.TrimEnd(';') + ";$bin").TrimStart(';')
        [Environment]::SetEnvironmentVariable('Path', $novo, 'User')
    }
    $env:Path = "$env:Path;$bin"

    Set-Location $projeto

    Passo 'Preparando dependências Flutter (a pasta Android já está incluída no projeto)...'
    # Não executar 'flutter create .' aqui: isso poderia sobrescrever ajustes
    # específicos do Manifest Android e as configurações de rede debug/release.

    Passo 'Baixando as dependências...'
    & flutter pub get

    Passo 'Licenças do Android: digite y e aperte Enter em cada pergunta'
    & flutter doctor --android-licenses

    Passo 'Verificação final'
    & flutter doctor

    Write-Host ''
    Write-Host 'Pronto! Feche o Android Studio inteiro e abra de novo.' -ForegroundColor Green
} catch {
    Write-Host ''
    Write-Host "Deu erro: $_" -ForegroundColor Red
}
