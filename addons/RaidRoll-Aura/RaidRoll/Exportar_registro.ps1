# Exportar_registro.ps1 - Raid Roll (Comunidad Aura)
# Adaptado y modificado por Ozmage para WowAura - 08/12/2026
# Lee el registro de botín guardado por el addon (botón «Guardar en archivo»)
# y lo escribe en el Escritorio como .txt y .csv.

$ErrorActionPreference = 'Stop'
try {
    $addon = Split-Path -Parent $MyInvocation.MyCommand.Path
    $wow   = (Resolve-Path (Join-Path $addon '..\..\..')).Path
    $wtf   = Join-Path $wow 'WTF\Account'

    Write-Host ''
    Write-Host '  Raid Roll - Comunidad Aura: exportar registro de botin' -ForegroundColor Cyan
    Write-Host "  Carpeta del juego: $wow"
    Write-Host ''

    if (-not (Test-Path -LiteralPath $wtf)) {
        throw "No se encontro la carpeta $wtf . Este archivo debe estar en Interface\AddOns\RaidRoll dentro de la carpeta del juego."
    }

    # Archivo de datos de la cuenta: WTF\Account\<CUENTA>\SavedVariables\RaidRoll.lua
    $archivos = Get-ChildItem -LiteralPath $wtf -Recurse -Filter 'RaidRoll.lua' -ErrorAction SilentlyContinue |
        Where-Object { $_.DirectoryName -match 'Account\\[^\\]+\\SavedVariables$' } |
        Where-Object { (Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8) -match '\["exportado"\]' } |
        Sort-Object LastWriteTime -Descending

    if (-not $archivos) {
        throw 'No hay ningun registro preparado. En el juego: /rr registro -> Exportar -> Guardar en archivo -> Recargar ahora. Despues vuelve a ejecutar este archivo.'
    }

    $origen = $archivos[0]
    Write-Host "  Leyendo: $($origen.FullName)"

    $texto   = Get-Content -LiteralPath $origen.FullName -Encoding UTF8
    $salida  = New-Object System.Collections.Generic.List[string]
    $fecha   = ''
    $enExp   = $false
    $enLin   = $false

    foreach ($l in $texto) {
        if (-not $enExp) {
            if ($l -match '^\s*\["exportado"\]\s*=\s*\{') { $enExp = $true }
            continue
        }
        if ($enLin) {
            if ($l -match '^\s*\},?\s*$') { $enLin = $false; continue }
            if ($l -match '^\s*"(.*)",\s*(--\s*\[\d+\])?\s*$') {
                $s = [regex]::Replace($matches[1], '\\(.)', { param($m) $m.Groups[1].Value })
                $salida.Add($s)
            }
            continue
        }
        if ($l -match '^\s*\["fecha"\]\s*=\s*"(.*)",') { $fecha = $matches[1] }
        if ($l -match '^\s*\["lineas"\]\s*=\s*\{') { $enLin = $true; continue }
        if ($l -match '^\s*\},?\s*$') { break }
    }

    if ($salida.Count -eq 0) { throw 'El registro guardado esta vacio.' }

    $escritorio = [Environment]::GetFolderPath('Desktop')
    $nombre     = 'Registro_botin_Aura_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm')
    $utf8       = New-Object System.Text.UTF8Encoding($true)
    $txt        = Join-Path $escritorio ($nombre + '.txt')
    $csv        = Join-Path $escritorio ($nombre + '.csv')

    [System.IO.File]::WriteAllLines($txt, $salida, $utf8)
    [System.IO.File]::WriteAllLines($csv, $salida, $utf8)

    Write-Host ''
    Write-Host "  Listo: $($salida.Count - 1) registros (guardados en el juego el $fecha)" -ForegroundColor Green
    Write-Host "  $txt"
    Write-Host "  $csv"
    Write-Host ''
    Write-Host '  El .txt se abre con el Bloc de notas y el .csv con Excel.'
}
catch {
    Write-Host ''
    Write-Host ('  ERROR: ' + $_.Exception.Message) -ForegroundColor Red
}
Write-Host ''
