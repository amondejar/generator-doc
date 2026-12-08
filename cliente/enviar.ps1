<#
.SYNOPSIS
  Envía una carpeta al generador de documentos (tu web de Render), espera al agente
  y descarga el resultado en <carpeta>\resultados\.

.DESCRIPTION
  Qué envía de la carpeta (solo los ficheros de primer nivel):
    instrucciones.md   -> instrucciones (opcional)
    indicaciones.txt   -> "Qué hay que hacer": por ejemplo, el enunciado copiado del papel (opcional)
    plantilla.txt      -> id de la plantilla a usar, por ejemplo lmsgi-supuestos (opcional)
    el resto           -> documentación: PDF, apuntes, fotos JPG/PNG, .zip…
  Se ignoran la carpeta resultados\ y los ficheros .ps1 / .cmd.

  La primera vez pide la URL y la clave de acceso y las guarda en
  %APPDATA%\generator-doc\config.json (la clave, cifrada para tu usuario de Windows).

.EXAMPLE
  .\enviar.ps1 C:\pruebas\ut02
.EXAMPLE
  .\enviar.ps1 C:\pruebas\ut02 -Plantilla lmsgi-supuestos -Texto "UT02 · HTML y CSS. 2 supuestos de 90 minutos."
.EXAMPLE
  .\enviar.ps1 -Configurar        # cambiar URL, clave o plantilla por defecto
#>
param(
  [Parameter(Position = 0)][string]$Carpeta = (Get-Location).Path,
  [string]$Plantilla,
  [string]$Texto,
  [switch]$Configurar,
  [switch]$SinDescomprimir,
  [switch]$NoAbrir
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

$ConfigDir  = Join-Path $env:APPDATA 'generator-doc'
$ConfigFile = Join-Path $ConfigDir 'config.json'

function Guardar-Config {
  Write-Host 'Configuración del generador de documentos' -ForegroundColor Cyan
  $url = (Read-Host 'URL del servicio (p. ej. https://generador-docs-xxxx.onrender.com)').Trim().TrimEnd('/')
  $clave = Read-Host 'Clave de acceso (API_ACCESS_KEY de Render)' -AsSecureString
  $plant = (Read-Host 'Plantilla por defecto (Intro = ninguna; p. ej. lmsgi-supuestos)').Trim()
  New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null
  $json = [pscustomobject]@{ url = $url; clave = (ConvertFrom-SecureString $clave); plantilla = $plant } | ConvertTo-Json
  [IO.File]::WriteAllText($ConfigFile, $json, (New-Object Text.UTF8Encoding $false))
  Write-Host "Guardado en $ConfigFile (la clave va cifrada para tu usuario de Windows)." -ForegroundColor Green
}

function Fallar([string]$mensaje) {
  Write-Host ''
  Write-Host $mensaje -ForegroundColor Red
  exit 1
}

# --- Configuración ---------------------------------------------------------
if ($Configurar -or -not (Test-Path $ConfigFile)) {
  Guardar-Config
  if ($Configurar) { exit 0 }
}
$cfg   = [IO.File]::ReadAllText($ConfigFile) | ConvertFrom-Json
$Url   = $cfg.url
$Clave = (New-Object System.Net.NetworkCredential('', (ConvertTo-SecureString $cfg.clave))).Password
$H     = @{ 'X-Api-Key' = $Clave }

# --- Qué enviar ------------------------------------------------------------
if (-not (Test-Path $Carpeta -PathType Container)) { Fallar "No existe la carpeta $Carpeta" }
$Carpeta    = (Resolve-Path $Carpeta).Path
$SalidaBase = Join-Path $Carpeta 'resultados'

$fInstr = Join-Path $Carpeta 'instrucciones.md'
$fIndic = Join-Path $Carpeta 'indicaciones.txt'
$fPlant = Join-Path $Carpeta 'plantilla.txt'

# Prioridad de la plantilla: -Plantilla > plantilla.txt > configuración
if (-not $PSBoundParameters.ContainsKey('Plantilla')) {
  if (Test-Path $fPlant) { $Plantilla = ([IO.File]::ReadAllText($fPlant)).Trim() }
  else { $Plantilla = $cfg.plantilla }
}

$especiales = @('instrucciones.md', 'indicaciones.txt', 'plantilla.txt')
$docs = @(Get-ChildItem -LiteralPath $Carpeta -File | Where-Object {
  ($especiales -notcontains $_.Name.ToLower()) -and ($_.Extension -notin '.ps1', '.cmd')
})
$raros = @($docs | Where-Object { $_.FullName -match '[;,"]' })
if ($raros.Count -gt 0) { Fallar ("Renombra estos ficheros (no pueden llevar ; , ni comillas):`n  " + ($raros.Name -join "`n  ")) }

# El texto de -Texto o de indicaciones.txt se envía desde un fichero temporal en UTF-8
$tmpTexto = $null
if ($Texto) {
  $tmpTexto = [IO.Path]::GetTempFileName()
  [IO.File]::WriteAllText($tmpTexto, $Texto, (New-Object Text.UTF8Encoding $false))
} elseif (Test-Path $fIndic) {
  $tmpTexto = $fIndic
}

if (-not $Plantilla -and -not (Test-Path $fInstr) -and -not $tmpTexto) {
  Fallar "No hay nada que pedir: pon un instrucciones.md o un indicaciones.txt en la carpeta, usa -Texto o indica una plantilla."
}

Write-Host ''
Write-Host "Carpeta:    $Carpeta" -ForegroundColor Cyan
Write-Host ("Plantilla:  " + ($(if ($Plantilla) { $Plantilla } else { '(ninguna)' })))
if (Test-Path $fInstr) { Write-Host 'Instrucc.:  instrucciones.md' }
if ($tmpTexto) { Write-Host ('Indicac.:   ' + ($(if ($Texto) { '-Texto' } else { 'indicaciones.txt' }))) }
Write-Host ("Documentos: {0}" -f $(if ($docs.Count) { ($docs.Name -join ', ') } else { '(ninguno: usará la memoria del agente)' }))
Write-Host ''

# --- Despertar el servicio (plan Free) -------------------------------------
Write-Host 'Conectando con el servicio (si estaba dormido puede tardar un minuto)...'
try { $null = Invoke-RestMethod "$Url/health" -TimeoutSec 120 -UseBasicParsing }
catch { Fallar "No se puede conectar con $Url : $($_.Exception.Message)" }

# --- Enviar ----------------------------------------------------------------
$curlArgs = @('-sS', '--max-time', '600', '-X', 'POST', "$Url/trabajos",
              '-H', "X-Api-Key: $Clave", '-w', '\n%{http_code}')
if ($Plantilla)        { $curlArgs += @('-F', "plantilla=$Plantilla") }
if (Test-Path $fInstr) { $curlArgs += @('-F', "instrucciones=@$fInstr") }
if ($tmpTexto)         { $curlArgs += @('-F', "instruccionesTexto=<$tmpTexto") }
foreach ($d in $docs)  { $curlArgs += @('-F', "archivos=@$($d.FullName)") }

Write-Host 'Enviando...'
$respuesta = @(& curl.exe @curlArgs)
$codigoCurl = $LASTEXITCODE
if ($Texto -and $tmpTexto) { Remove-Item $tmpTexto -ErrorAction SilentlyContinue }
if ($codigoCurl -ne 0) { Fallar "Error al enviar (curl $codigoCurl): $($respuesta -join ' ')" }

$http   = $respuesta[-1].Trim()
$cuerpo = if ($respuesta.Count -gt 1) { $respuesta[0..($respuesta.Count - 2)] -join "`n" } else { '' }
try { $j = $cuerpo | ConvertFrom-Json } catch { $j = $null }
if ($http -ne '202') {
  $motivo = if ($j -and $j.detail) { $j.detail } elseif ($http -eq '401') { 'Clave incorrecta: ejecuta .\enviar.ps1 -Configurar' } else { $cuerpo }
  Fallar "El servicio respondió $http : $motivo"
}
$id = $j.id
Write-Host "Trabajo $($id.Substring(0, 8)) en cola." -ForegroundColor Green

# --- Esperar ---------------------------------------------------------------
$inicio = Get-Date
$fallos = 0
do {
  Start-Sleep -Seconds 5
  try {
    $t = Invoke-RestMethod "$Url/trabajos/$id" -Headers $H -TimeoutSec 60 -UseBasicParsing
    $fallos = 0
  } catch {
    $fallos++
    if ($fallos -ge 6) { Fallar "Se perdió la conexión con el servicio: $($_.Exception.Message)" }
    continue
  }
  $transcurrido = (Get-Date) - $inicio
  Write-Host ("`r{0,-11} {1:mm\:ss}   " -f $t.estado, $transcurrido) -NoNewline
} while ($t.estado -in 'EnCola', 'Procesando')
Write-Host ''

if ($t.sesionId) { Write-Host "Sesión del agente: $($t.sesionId)  (platform.claude.com/sessions)" -ForegroundColor DarkGray }
if ($t.estado -ne 'Terminado') {
  if ($t.resumen) { Write-Host $t.resumen -ForegroundColor DarkGray }
  Fallar "El trabajo terminó con error: $($t.mensaje)"
}

# --- Descargar -------------------------------------------------------------
New-Item -ItemType Directory -Force -Path $SalidaBase | Out-Null
$nombre = 'resultado-{0:yyyyMMdd-HHmm}' -f (Get-Date)
$zip = Join-Path $SalidaBase "$nombre.zip"
Invoke-WebRequest "$Url/trabajos/$id/resultado" -Headers $H -OutFile $zip -TimeoutSec 300 -UseBasicParsing

$destino = $zip
if (-not $SinDescomprimir) {
  $destino = Join-Path $SalidaBase $nombre
  Expand-Archive -LiteralPath $zip -DestinationPath $destino -Force
}

Write-Host ''
Write-Host 'Terminado.' -ForegroundColor Green
if ($t.costeUsd -ne $null) { Write-Host ("Coste aproximado: {0:N2} $" -f [double]$t.costeUsd) }
if ($t.mensaje) { Write-Host "Aviso: $($t.mensaje)" -ForegroundColor Yellow }
Write-Host 'Ficheros:'
$t.ficherosResultado | ForEach-Object { Write-Host "  $_" }
Write-Host "Guardado en: $destino" -ForegroundColor Cyan
if (-not $NoAbrir) { Invoke-Item $(if ($SinDescomprimir) { $SalidaBase } else { $destino }) }
