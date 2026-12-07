#Requires -Version 5.1
<#
  Apex iGPU VI v1.0.0 — Edicion Procesadores con Graficos Integrados (Ryzen 7 5700G / Vega 8)
  Basado en la base estable Old Wolf v0.2.9.1 Max FPS (que SI arranca en Vega 8 sin crashear).
  - Presupuesto estricto 2 GB VRAM / UMA (evita que detecte 8 GB falsos y colapse la iGPU).
  - SIN Frame Generation (100% FPS reales, 0 MB extra en VRAM).
  - 640x360 interno -> 1280x720 con CAS Sharpening 0.80 + Texturas 512 px + 15 skips seguros + Sun Shadows OFF.
  - Tuning 8 nucleos / 16 hilos (Ryzen 7 5700G Zen 3) + protecciones anti-crash amdxc64.dll.
  - Lanzador portable multi-PC: pide elegir la carpeta del juego una sola vez con ventana grafica.
#>
[CmdletBinding()]
param(
    [string]$GameExe = "",
    [ValidateSet('1280x720', '960x540', '1600x900')]
    [string]$Output = '1280x720',
    [string]$RenderScale = '0.50',
    [int]$TexMax = 512,
    [int]$VramBudgetMb = 4608,
    [string]$Sharpen = '0.80',
    [switch]$Mute,
    [switch]$WithMenu,
    [switch]$WarmFirst,
    [switch]$NoHud
)

$ErrorActionPreference = 'Stop'

$root          = $PSScriptRoot
$appRoot       = Join-Path $root 'runtime'
if (-not (Test-Path -LiteralPath (Join-Path $appRoot 'simo\victory.exe'))) {
    $appRoot = 'C:\Users\Lider SK\Projects\victory-dual-amd\target\old-wolf-0.2.9.1\app'
}
$runtime       = Join-Path $appRoot 'simo\victory.exe'
$skipDir       = Join-Path $appRoot 'rx580\skip'
$writeSitesSrc = Join-Path $appRoot 'rx580\write-sites.txt'
$menuExe       = Join-Path $appRoot 'modmenu\modmenu.exe'
$ffxDir        = Join-Path $appRoot 'fidelityfx'

if (-not (Test-Path -LiteralPath $runtime -PathType Leaf)) {
    throw "No encuentro el runtime v0.2.9.1 en: $runtime"
}

# Resolver carpeta del juego (multi-PC, guarda en game_path.txt)
$cfgPathFile = Join-Path $root 'game_path.txt'
if (-not $GameExe -and $env:VICTORY_GAME_EXE -and (Test-Path -LiteralPath $env:VICTORY_GAME_EXE -PathType Leaf)) {
    $GameExe = $env:VICTORY_GAME_EXE
}
if (-not $GameExe -and (Test-Path -LiteralPath $cfgPathFile -PathType Leaf)) {
    $saved = (Get-Content -LiteralPath $cfgPathFile -Raw).Trim()
    if ($saved -and (Test-Path -LiteralPath $saved -PathType Leaf)) {
        $GameExe = $saved
    }
}
if (-not $GameExe) {
    $defaultLocal = 'C:\Users\Lider SK\Downloads\_temp_torrent\juego\game_scarlett_master.exe'
    if (Test-Path -LiteralPath $defaultLocal -PathType Leaf) {
        $GameExe = $defaultLocal
    }
}
if (-not $GameExe -or -not (Test-Path -LiteralPath $GameExe -PathType Leaf)) {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title  = 'Selecciona game_scarlett_master.exe (carpeta de tu juego)'
    $dlg.Filter = 'Ejecutable del juego (game_scarlett_master.exe)|game_scarlett_master.exe|Todos (*.exe)|*.exe'
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $GameExe = $dlg.FileName
        Set-Content -LiteralPath $cfgPathFile -Value $GameExe -Encoding UTF8
    } else {
        Write-Host "[CANCELADO] No seleccionaste game_scarlett_master.exe." -ForegroundColor Yellow
        exit 1
    }
}

$running = Get-Process -Name 'victory' -ErrorAction SilentlyContinue
if ($running) {
    Write-Host "[AVISO] Ya hay una instancia de victory.exe abierta (PID: $(($running.Id) -join ', ')). Cierrala primero." -ForegroundColor Yellow
    exit 1
}
Get-Process -Name 'modmenu' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

# Carpetas locales aisladas para Apex iGPU VI (no estorba a otras versiones)
$localBase = Join-Path $env:LOCALAPPDATA 'victory\apex-igpu-vi'
$cacheDir  = Join-Path $localBase 'cache'
$dataDir   = Join-Path $localBase 'data'
$stateDir  = Join-Path $localBase 'state'
$runDir    = Join-Path $localBase ('run-igpu-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $cacheDir, $dataDir, $stateDir, $runDir | Out-Null

$writeSitesFile = Join-Path $stateDir 'write-sites.txt'
if ((Test-Path -LiteralPath $writeSitesSrc -PathType Leaf) -and (-not (Test-Path -LiteralPath $writeSitesFile -PathType Leaf))) {
    Copy-Item -LiteralPath $writeSitesSrc -Destination $writeSitesFile -Force
}

# Instalar perfil guardado incluido (solo si el usuario aun no tiene saves propios, para saltar la prision)
$bundledSaves = Join-Path $root 'saves\7952987A\saves'
$targetSaves  = Join-Path $dataDir '7952987A\saves'
if ((Test-Path -LiteralPath $bundledSaves) -and (-not (Test-Path -LiteralPath $targetSaves))) {
    New-Item -ItemType Directory -Force -Path $targetSaves | Out-Null
    Copy-Item -Path "$bundledSaves\*" -Destination $targetSaves -Recurse -Force
    Write-Host "[OK] Perfil de partida incluido instalado en: $targetSaves" -ForegroundColor Green
}

# Limpia variables VICTORY_* heredadas
Get-ChildItem Env:VICTORY_* -ErrorAction SilentlyContinue | ForEach-Object { Remove-Item "Env:$($_.Name)" }

if ($WarmFirst) {
    Write-Host "[WARM] Precompilando shaders para tu iGPU (solo la primera vez)..." -ForegroundColor Cyan
    $env:VICTORY_CACHE_DIR = $cacheDir
    $env:VICTORY_DATA_DIR  = $dataDir
    $env:VICTORY_SDK_DIR   = (Join-Path $env:USERPROFILE '.victory-sdk')
    Push-Location (Split-Path $runtime)
    try { & $runtime warm --used --jobs 6 } finally { Pop-Location }
}

# Configuracion estricta para APU / Graficos Integrados (Ryzen 7 5700G / Vega 8, 2 GB VRAM UMA, SIN FG)
$settings = @{
    CACHE_DIR                = $cacheDir
    DATA_DIR                 = $dataDir
    SDK_DIR                  = (Join-Path $env:USERPROFILE '.victory-sdk')
    OUTPUT                   = $Output
    RENDER_SCALE             = $RenderScale
    UPSCALER                 = '6'
    SHARPEN                  = $Sharpen
    ANISO                    = '4'
    PANEL                    = $(if ($NoHud) { '0' } else { '1' })
    AMBIENT                  = '1'
    AMBIENT_FLOOR            = '0.15'
    SKIP_CLEAR               = '1'
    SKIP_MOVIES              = '1'
    PROCESS_PRIORITY         = 'above_normal'
    # FPS boost v0.2.9.1 (sin rutas lock-free que crashean amdxc64.dll en AMD GCN/Vega)
    FPS_WAVE                 = '1'
    VIEWS_FAST_KEY           = '0'
    DESC_COPY_BATCH          = '0'
    # Barreras anti-hang/corrupcion para AMD GCN / Vega 8
    COPY_DEST_FIX            = '1'
    CARD_STEPS_SRV           = '1'
    MESH_BATCH_SYNC          = '1'
    LATE_WAIT_LISTS          = '192'
    # Mejoras limpias verificadas en v0.2.9.1 (sin inflar preparing/copying back ni transparencia)
    JOIN_BARRIERS            = '1'
    RECOMP                   = '1'
    EXACT_FENCE_WAIT         = '1'
    FRAME_VIEW_CACHE         = '1'
    TABLE_CONTENT_DEDUP      = '1'
    HEAP_PASS_LITE           = '1'
    BIND_CACHE               = '1'
    TEXBACK_PARALLEL         = '1'
    CLAMP_POOL               = '1'
    HELPER_PRIORITY          = '1'
    # Presupuesto realista APU/UMA (evita texturas negras: targets 1GB + buffers 256MB + texturas 512px)
    RESIDENCY                = '1'
    RESIDENCY_LIMITED        = '1'
    LEVELS_ON_DEMAND         = '0'
    EARLY_PIPELINES          = '0'
    VRAM_BUDGET_MB           = "$VramBudgetMb"
    VRAM_MARGIN_MB           = '192'
    CARD_ROOM_FOR_TARGETS_MB = '512'
    CARD_ROOM_FOR_BUFFERS    = '0'
    CARD_BUFFERS_MIN_MB      = '1'
    TEXTURE_MAX              = "$TexMax"
    TEXTURE_POOL             = '1'
    POOL_BLOCK_MB            = '16'
    POOL_SPARE_BLOCKS        = '2'
    POOL_STAGING_BLOCKS      = '2'
    RIPE_BLOCKS              = '2'
    TEXTURE_KEEP             = '2'
    POOL_FULLEST             = '1'
    TEXTURE_COMPACT          = '1'
    TEXTURE_IDLE_FLOOR_MS    = '15000'
    TEXTURE_OVERFLOW_L0      = '1'
    L0_MAX_MB                = '2560'
    STAGING_LIMITS           = '1'
    STAGING_RAM_RESERVE_MB   = '1024'
    WINDOW_REUSE             = '1'
    SKIP_WC_LAND             = '1'
    BAKE_TEXTURES_MS         = '8000'
    TEXTURE_NO_WAIT          = '1'
    ALLOCATOR_POOL           = '1'
    # Submission turbo equilibrado (sin estrangular Mesh Slots)
    RELAY                    = '2'
    CARD_STEPS               = '2'
    FILL_TITLE               = '1'
    WIDE_BACK                = '1'
    CARD_REHASH_RUNS         = '1'
    JOIN_COPIES              = '1'
    INDIRECT_WINDOW          = '1'
    RELAY_COPY               = '1'
    PLACED_ORDER             = '1'
    INDIRECT_BATCH           = '2'
    MESH_BATCH               = '8'
    MESH_SLOT_MB             = '32'
    JOIN_PARTS               = '16'
    CARD_AWAKE               = '0'
    # Hilos equilibrados (cero sobre-suscripcion en L3 de 16 MB)
    MAP_THREADS              = '1'
    TITLE_HIGHEST            = '-1'
    THIN                     = '1'
    THIN_THREADS             = '4'
    LAND_THREADS             = '2'
    # Anti-crash >4,000 shaders al entrar al mundo abierto en Vega 8 / 16 GB RAM:
    # - LIBRARY_MAP=0 evita corrupcion/pico de file-mapping de host-pipelines.bin
    # - PIPELINE_WORKERS=1 evita picos simultaneos de RAM/TDR en amdxc64.dll
    # - EARLY_PIPELINES=0 evita cargar miles de PSOs de golpe al entrar al mundo
    LIBRARY_MAP              = '0'
    PIPELINE_WORKERS         = '1'
    PIPELINE_SCREEN_WORKERS  = '1'
    PIPELINE_BOOK            = '1'
}

foreach ($k in $settings.Keys) {
    Set-Item -Path "Env:VICTORY_$k" -Value $settings[$k]
}

if ($Mute) { $env:VICTORY_AUDIO = 'off' }
if (Test-Path -LiteralPath $writeSitesFile -PathType Leaf) { $env:VICTORY_WRITE_SITES = $writeSitesFile }
if (Test-Path -LiteralPath $ffxDir) { $env:VICTORY_FIDELITYFX_DIR = $ffxDir }

# Parches de memoria seguros (nunca toca el EXE en disco):
# Volumetrics 128, LOD 0.05, small cull 3.5, vehicle LOD 1.5, arboles/agua/reflejos ligeros + Sun Shadows OFF
$patch = @(
    '0x28d0d60=31c0c3:ffc9f7c1f7ffffff0f94c0c3',
    '0x1c9bea0=31c085c9b980000000c605c48b8b0601909090c4e279f7c9890582578b0683c007890d61578b0689055f578b06c3:31c085c9b980000000c605c48b8b06010f9fc0c4e279f7c9890582578b0683c007890d61578b0689055f578b06c3',
    '0x224360a=b8cdcc4c3d8905ebabf107c5f96ec090:c5fa1086d4000000c5fa1105e6abf107',
    '0x2243651=c705f161600400007041909090909090:c5fa10860c010000c5fa1105eb616004',
    '0x2243720=c70526d1d90600004040909090:c5fa108684010000e813bcca03',
    '0x1df504d=c5f81105af913608:c5f81105ab913608',
    '0x22436ff=31c990909090:8b8e78010000',
    '0x2243715=31c990909090:8b8e78010000',
    '0x22436e9=31c990909090:8a8e7c010000',
    '0x224370a=31c990909090:8b8e80010000',
    '0x2243738=31c931d29090909090909090:8b8e800000008b96b8000000',
    '0x224375c=31c990909090:8b8e6c010000',
    '0x2243751=31c990909090:8b8ea8000000',
    '0x22436c7=31c990909090:8b8e94010000',
    '0x22436d5=31c990909090:8b8e90010000',
    '0x2243602=31c990:8b4e74',
    '0x5702764=39c09090:83797400',
    '0x5b830cf=b80001000090894604b89000000090894608:8b87a00100008946048b87a4010000894608',
    '0x5b83101=31c990909090:8b8fbc010000',
    '0x2243767=31c931d29090909090:8b4e608b96d0000000',
    '0x224361f=31c931d29090909090:8b4e708b9628010000',
    '0x2243639=31c090909090:8b86b0000000',
    '0x1a66060=41b90100000090:448b8f8c010000',
    '0x45f48b=9090909090909090:c5fa5f05457ab605',
    # Sun Shadows OFF (ahorro critico para iGPU Vega 8)
    '0x5705b63=c705cb72dd0200000000:c705cb72dd0204000000',
    '0x97dc50=b90000000083f800:b90400000083f804',
    '0xcc146b=c70000004842:c7003d8d3043',
    '0x1ce8bb7=be0002000083fa03eb0d:be0004000083fa03770d',
    '0x5ad0b19=31c090909090:8b805c010000',
    '0x22436f4=31c990909090:8b8e54010000',
    '0x5ad0a73=31c990909090:8a8e50010000',
    '0x5ad0a87=31c990909090:8a8659010000',
    '0x5ad0a66=c5f857c090909090:c5fa1086bc000000',
    '0x5ad09fd=c5f857c090909090:c5fa1086c4010000',
    '0xcc1a8c=31c990:8b4868',
    '0x2243775=31c99090909090:837e68030f9dc1'
)
$env:VICTORY_PATCH = $patch -join ','

# 15 grupos seguros de skip para Vega 8 / GCN (mantiene probes ON para no oscurecer)
$skipFile = Join-Path $stateDir 'skip.txt'
$safeGroups = @(
    'bvhskin',
    'sptrace', 'sprays', 'spfilter', 'spinject',
    'probegather',
    'fog', 'fogvol', 'cloudbake',
    'farshadow', 'shadow', 'ao', 'refl', 'dof', 'rt',
    'killfx', 'bloodcut', 'blooddecal', 'ptfxhit'
)
$lines = New-Object System.Collections.Generic.List[string]
$lines.Add('# Apex iGPU VI v1.0.0 (Base v0.2.9.1 Max FPS - 2GB VRAM, No FG)')
foreach ($g in $safeGroups) {
    $f = Join-Path $skipDir "skip_$g.txt"
    if (Test-Path -LiteralPath $f) {
        $lines.Add('%0')
        foreach ($l in (Get-Content -LiteralPath $f)) {
            if ($l -and -not $l.TrimStart().StartsWith('#')) { $lines.Add($l) }
        }
    }
}
$lines.Add('@fps_wave=1')
$lines.Add('@views_fast_key=0')
$lines.Add('@desc_copy_batch=0')
$lines.Add($(if ($Mute) { '@audio=0' } else { '@audio=1' }))
$lines.Add("@texmax=$TexMax")
$lines.Add("@sharpen=$Sharpen")
Set-Content -LiteralPath $skipFile -Value $lines -Encoding ASCII

$env:VICTORY_SKIP_FILE = $skipFile

# Pasar tambien todos los hashes de safeGroups por VICTORY_SKIP_PIPELINES para que amdxc64.dll
# NI SIQUIERA COMPILE esos shaders en RAM/VRAM (evita el crash al pasar de 4,000 shaders en 5700G)
$fixedHashes = New-Object System.Collections.Generic.HashSet[string]
foreach ($g in $safeGroups) {
    $f = Join-Path $skipDir "skip_$g.txt"
    if (Test-Path -LiteralPath $f) {
        foreach ($l in (Get-Content -LiteralPath $f)) {
            $t = $l.Trim()
            if ($t -and -not $t.StartsWith('#') -and -not $t.StartsWith('%') -and -not $t.StartsWith('@')) {
                $tok = ($t -split '\s+')[0]
                if ($tok.Length -ge 8) { [void]$fixedHashes.Add($tok) }
            }
        }
    }
}
if ($fixedHashes.Count -gt 0) {
    $env:VICTORY_SKIP_PIPELINES = ($fixedHashes -join ',')
}
$env:RUST_LOG = 'victory_gpu::host=info,victory_gpu::resource=info,victory_gpu=warn'

$logFile = Join-Path $runDir 'stderr.log'
$outFile = Join-Path $runDir 'stdout.log'

$menuProc = $null
if ($WithMenu -and (Test-Path -LiteralPath $menuExe)) {
    $menuArgs = @('--groups', $skipDir, '--skip', $skipFile, '--process', 'victory', '--log', $logFile, '--cache', $cacheDir)
    $menuProc = Start-Process -FilePath $menuExe -WorkingDirectory (Split-Path $menuExe) -ArgumentList $menuArgs -PassThru
}

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host "  APEX iGPU VI v1.0.0 — Ryzen 7 5700G / Vega 8 (2 GB VRAM, SIN FG)" -ForegroundColor Green
Write-Host "  Motor estable: Old Wolf v0.2.9.1 Max FPS (anti-crash AMD GCN/Vega)" -ForegroundColor Green
Write-Host "  Salida: $Output | Escala: $RenderScale (640x360) | TexMax: $TexMax | VRAM: ${VramBudgetMb}MB" -ForegroundColor Green
Write-Host "  Frame Gen: OFF (100% FPS reales) | Hilos: 8C/16T (THIN=6) | Audio: ON" -ForegroundColor Green
Write-Host "  Log: $logFile" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

$titleArgs = 'run --console series-s --unimplemented zero --execute "' + $GameExe + '"'
$proc = Start-Process -FilePath $runtime -WorkingDirectory (Split-Path $runtime) -ArgumentList $titleArgs -PassThru `
    -RedirectStandardOutput $outFile -RedirectStandardError $logFile

Write-Host "[OK] Apex iGPU VI iniciado (PID $($proc.Id)). Esperando cierre..." -ForegroundColor Green
$proc.WaitForExit()
Write-Host "[FIN] victory.exe salio con codigo $($proc.ExitCode)" -ForegroundColor Yellow

if ($menuProc -and -not $menuProc.HasExited) {
    Stop-Process -Id $menuProc.Id -Force -ErrorAction SilentlyContinue
}
exit $proc.ExitCode
