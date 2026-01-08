# =========================================Implementa-CustomAppBar-Avanzato.ps1===================
# POWERSHELL SCRIPT AVANZATO PER SOSTITUZIONE APP BAR
# ============================================================
# Versione 2.0 - Con rilevamento automatico e backup intelligente
# ============================================================
# Implementa-CustomAppBar-Avanzato.ps1
# Configurazione progetto
$ProjectPath = "C:\LiveScore"  # MODIFICA QUI IL PERCORSO
$ScreensPath = "$ProjectPath\lib\screens"
$WidgetsPath = "$ProjectPath\lib\widgets"
$CustomAppBarFile = "custom_app_bar.dart"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  IMPLEMENTAZIONE AVANZATA CUSTOM APP BAR" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "Progetto: $ProjectPath" -ForegroundColor White
Write-Host ""

# ========== VERIFICA INIZIALE ==========
Write-Host "[1/4] 🔍 VERIFICA STRUTTURA PROGETTO..." -ForegroundColor Yellow

if (-not (Test-Path $ProjectPath)) {
Write-Host "❌ ERRORE: Percorso progetto non valido!" -ForegroundColor Red
Write-Host "   Percorso: $ProjectPath" -ForegroundColor Yellow
exit 1
}

if (-not (Test-Path $ScreensPath)) {
Write-Host "❌ ERRORE: Cartella screens non trovata!" -ForegroundColor Red
Write-Host "   Crea la struttura: lib/screens/" -ForegroundColor Yellow
exit 1
}

if (-not (Test-Path "$WidgetsPath\$CustomAppBarFile")) {
Write-Host "❌ ERRORE: File $CustomAppBarFile non trovato!" -ForegroundColor Red
Write-Host "   Percorso atteso: $WidgetsPath\$CustomAppBarFile" -ForegroundColor Yellow
Write-Host "   Crea prima il file custom_app_bar.dart" -ForegroundColor Yellow
exit 1
}

Write-Host "✅ Struttura progetto verificata" -ForegroundColor Green

# ========== ANALISI FILE DART ==========
Write-Host "`n[2/4] 📊 ANALISI FILE DART..." -ForegroundColor Yellow

# Funzione per rilevare tipo di screen
function Get-ScreenType {
param([string]$FilePath)

$content = Get-Content $FilePath -Raw
$fileName = (Split-Path $FilePath -Leaf).ToLower()

# Pattern di rilevamento
if ($content -match "class.*Screen.*extends.*StatefulWidget") {
if ($content -match "csv.*viewer|CSV.*Viewer") {
return "CSV_VIEWER"
}
elseif ($content -match "ricerca.*database|Ricerca.*Database|FTS|search") {
return "RICERCA_DB"
}
elseif ($content -match "gestione.*variazioni|Gestione.*Variazioni") {
return "GESTIONE_PRINCIPALE"
}
elseif ($content -match "lista.*spartiti|Lista.*Spartiti") {
return "LISTA_SPARTITI"
}
elseif ($content -match "gestione.*dati.*globali|Gestione.*Dati.*Globali") {
return "GESTIONE_DATI"
}
elseif ($content -match "importa.*csv|Importa.*CSV|dichiarazione.*file") {
return "IMPORTA_CSV"
}
elseif ($content -match "elenco.*volumi|Elenco.*Volumi") {
return "GESTIONE_VOLUMI"
}
elseif ($content -match "popola.*cataloghi|Popola.*Cataloghi") {
return "POPOLA_CATALOGHI"
}
elseif ($content -match "gestione.*indici|Gestione.*Indici") {
return "GESTIONE_INDICI"
}
elseif ($content -match "esporta.*csv|Esporta.*CSV") {
return "ESPORTA_CSV"
}
else {
return "GENERICO"
}
}
return "NON_SCREEN"
}

# Configurazioni predefinite per tipo di screen
$ScreenTypeConfigs = @{
"CSV_VIEWER" = @{
ScreenName = "CSV Viewer"
Type = "CustomAppBar"
Subtitle1 = "'Cartella: `$_percorsoPdfForAppBar'"
Subtitle2 = "_currentFilePath.isNotEmpty ? 'File: `$_currentFilePath (`$_csvData.length righe)' : null"
Template = @"
CustomAppBar(
screenName: 'CSV Viewer',
subtitle1: 'Cartella: `$_percorsoPdfForAppBar',
subtitle2: _currentFilePath.isNotEmpty ? 'File: `$_currentFilePath (`$_csvData.length righe)' : null,
actions: [
IconButton(
icon: const Icon(Icons.terminal),
onPressed: () { /* logica console */ },
tooltip: 'Mostra/Nascondi Log',
),
IconButton(
icon: const Icon(Icons.photo),
onPressed: _cambiaBackground,
tooltip: 'Cambia Background',
),
],
)
"@
}

"RICERCA_DB" = @{
ScreenName = "Ricerca Database"
Type = "CustomAppBar"
Subtitle1 = "'Catalogo: `$nomeCatalogo'"
Subtitle2 = "_queryResults.isNotEmpty ? '`$_queryResults.length risultati' : null"
BackgroundColor = "Colors.indigo[900]!"
Template = @"
CustomAppBar(
screenName: 'Ricerca Database',
subtitle1: 'Catalogo: `$nomeCatalogo',
subtitle2: _queryResults.isNotEmpty ? '`$_queryResults.length risultati' : null,
backgroundColor: Colors.indigo[900]!,
actions: [
if (_queryResults.isNotEmpty)
Chip(
label: Text('`$_queryResults.length'),
backgroundColor: Colors.green,
labelStyle: const TextStyle(color: Colors.white, fontSize: 12),
),
],
)
"@
}

"GESTIONE_PRINCIPALE" = @{
ScreenName = "Gestione Database"
Type = "CustomAppBar"
Subtitle1 = "_isLoading ? 'Caricamento...' : databaseService.activeCatalogDbName"
Subtitle2 = "_cataloghi.isNotEmpty ? '`$_cataloghi.length cataloghi' : null"
Template = @"
CustomAppBar(
screenName: 'Gestione Database',
subtitle1: _isLoading ? 'Caricamento...' : databaseService.activeCatalogDbName,
subtitle2: _cataloghi.isNotEmpty ? '`$_cataloghi.length cataloghi' : null,
actions: [
IconButton(
icon: const Icon(Icons.terminal),
onPressed: () { setState(() { _showConsole = !_showConsole; }); },
tooltip: _showConsole ? 'Nascondi Log' : 'Mostra Log',
),
IconButton(
icon: const Icon(Icons.photo),
onPressed: _cambiaBackground,
tooltip: 'Cambia Background',
),
],
)
"@
}

"LISTA_SPARTITI" = @{
ScreenName = "Lista Spartiti"
Type = "CustomAppBar"
Subtitle1 = "widget.nomeCatalogo"
Subtitle2 = "_spartiti.isNotEmpty ? '`$_spartiti.length brani' : 'Nessun brano'"
BackgroundColor = "Colors.teal[800]!"
Template = @"
CustomAppBar(
screenName: 'Lista Spartiti',
subtitle1: widget.nomeCatalogo,
subtitle2: _spartiti.isNotEmpty ? '`$_spartiti.length brani' : 'Nessun brano',
backgroundColor: Colors.teal[800]!,
)
"@
}

"GESTIONE_DATI" = @{ ScreenName = "Gestione Dati Globali"; Type = "SimpleCustomAppBar" }
"IMPORTA_CSV" = @{ ScreenName = "Importa CSV"; Type = "SimpleCustomAppBar" }
"GESTIONE_VOLUMI" = @{ ScreenName = "Gestione Volumi"; Type = "SimpleCustomAppBar" }
"POPOLA_CATALOGHI" = @{ ScreenName = "Popola Cataloghi"; Type = "SimpleCustomAppBar" }
"GESTIONE_INDICI" = @{ ScreenName = "Gestione Indici"; Type = "SimpleCustomAppBar" }
"ESPORTA_CSV" = @{ ScreenName = "Esporta CSV"; Type = "SimpleCustomAppBar" }
"GENERICO" = @{ ScreenName = "Gestione"; Type = "SimpleCustomAppBar" }
}

# Rileva tutti i file Dart
$dartFiles = Get-ChildItem -Path $ScreensPath -Filter "*.dart" -File |
Where-Object {
$_.Name -notin @("main.dart", "main_screen.dart") -and
$_.Name -notmatch "_test\.dart$" -and
$_.Name -notmatch "^test_"
}

Write-Host "📁 Trovati $($dartFiles.Count) file Dart" -ForegroundColor Cyan

# Analizza ogni file
$analysisResults = @()
foreach ($file in $dartFiles) {
$screenType = Get-ScreenType -FilePath $file.FullName
$analysisResults += [PSCustomObject]@{
File = $file
Type = $screenType
Config = $ScreenTypeConfigs[$screenType]
}

Write-Host "   • $($file.Name) → $screenType" -ForegroundColor Gray
}

# ========== BACKUP INTELLIGENTE ==========
Write-Host "`n[3/4] 💾 CREAZIONE BACKUP..." -ForegroundColor Yellow

$backupDir = "$ProjectPath\backup_appbar_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null

# Backup solo dei file che verranno modificati
$filesToBackup = $analysisResults | Where-Object { $_.Type -ne "NON_SCREEN" }
foreach ($item in $filesToBackup) {
$backupFile = Join-Path $backupDir $item.File.Name
Copy-Item $item.File.FullName $backupFile -Force
}

Write-Host "✅ Backup creato in: $backupDir ($($filesToBackup.Count) file)" -ForegroundColor Green

# ========== IMPLEMENTAZIONE CUSTOM APP BAR ==========
Write-Host "`n[4/4] 🔧 IMPLEMENTAZIONE CUSTOM APP BAR..." -ForegroundColor Yellow

function Update-DartFile {
param(
[System.IO.FileInfo]$File,
[string]$ScreenType,
[hashtable]$Config
)

$fileName = $File.Name
$filePath = $File.FullName

Write-Host "`n   📝 Elaborazione: $fileName" -ForegroundColor Yellow
Write-Host "     Tipo: $ScreenType" -ForegroundColor Gray

try {
$content = Get-Content $filePath -Raw

# 1. Aggiungi import se manca
$importStatement = "import '../widgets/custom_app_bar.dart';"
if ($content -notmatch [regex]::Escape($importStatement)) {
# Inserisci dopo l'ultimo import
$importPattern = "(import\s+['\"][^'\"]+['\"];)"
$importMatches = [regex]::Matches($content, $importPattern)

if ($importMatches.Count -gt 0) {
$lastImport = $importMatches[-1]
$newContent = $content.Insert($lastImport.Index + $lastImport.Length, "`n$importStatement")
$content = $newContent
Write-Host "     [+] Aggiunto import" -ForegroundColor Green
}
}

# 2. Genera il codice CustomAppBar
$appBarCode = ""
if ($Config.Type -eq "SimpleCustomAppBar") {
$appBarCode = @"
SimpleCustomAppBar(
screenName: '$($Config.ScreenName)',
)
"@
} else {
if ($Config.ContainsKey("Template")) {
$appBarCode = $Config.Template
} else {
$appBarCode = Build-CustomAppBarCode -Config $Config
}
}

# 3. Cerca e sostituisci AppBar esistente
$replaced = $false

# Pattern 1: AppBar classica
$appBarPattern = 'appBar:\s*AppBar\s*\(([\s\S]*?)\)\s*,'
if ($content -match $appBarPattern) {
$oldAppBar = $matches[0]
$newContent = $content -replace [regex]::Escape($oldAppBar), "appBar: $appBarCode,"
$content = $newContent
$replaced = $true
Write-Host "     ✅ Sostituita AppBar esistente" -ForegroundColor Green
}

# Pattern 2: Scaffold senza AppBar (aggiungiamo)
if (-not $replaced) {
$scaffoldPattern = 'return\s+Scaffold\s*\(\s*'
if ($content -match $scaffoldPattern) {
$scaffoldMatch = $matches[0]
$newScaffold = $scaffoldMatch -replace 'return\s+Scaffold\s*\(\s*', "return Scaffold(`n    appBar: $appBarCode,`n    "

$newContent = $content -replace [regex]::Escape($scaffoldMatch), $newScaffold
$content = $newContent
$replaced = $true
Write-Host "     ✅ Aggiunta AppBar a Scaffold" -ForegroundColor Green
}
}

# Pattern 3: Widget build che restituisce Scaffold
if (-not $replaced) {
$buildPattern = 'Widget\s+build\s*\([^)]*\)\s*{([\s\S]*?)return\s+Scaffold\s*\(([\s\S]*?)body:'
if ($content -match $buildPattern) {
$scaffoldPart = $matches[2]
$newScaffold = "Scaffold(`n    appBar: $appBarCode,`n    $scaffoldPart"

$newContent = $content -replace [regex]::Escape("Scaffold(`n    $scaffoldPart"), $newScaffold
$content = $newContent
$replaced = $true
Write-Host "     ✅ Inserita AppBar nel metodo build" -ForegroundColor Green
}
}

if ($replaced) {
# Salva le modifiche
Set-Content -Path $filePath -Value $content -Encoding UTF8 -NoNewline

# Verifica sintassi base
if ($content -match "appBar:\s*($($Config.Type))\s*\(") {
Write-Host "     ✓ Verifica sintassi: OK" -ForegroundColor Green
}

return $true
} else {
Write-Host "     ⚠️  Nessuna AppBar trovata o sostituita" -ForegroundColor Yellow
return $false
}
}
catch {
Write-Host "     ❌ Errore: $_" -ForegroundColor Red
return $false
}
}

function Build-CustomAppBarCode {
param([hashtable]$Config)

$code = "    $($Config.Type)(`n"
$code += "      screenName: '$($Config.ScreenName)',`n"

if ($Config.ContainsKey("Subtitle1")) {
$code += "      subtitle1: $($Config.Subtitle1),`n"
}

if ($Config.ContainsKey("Subtitle2")) {
$code += "      subtitle2: $($Config.Subtitle2),`n"
}

if ($Config.ContainsKey("BackgroundColor")) {
$code += "      backgroundColor: $($Config.BackgroundColor),`n"
}

if ($Config.ContainsKey("Actions")) {
$code += "      actions: $($Config.Actions),`n"
}

$code += "    )"
return $code
}

# Elabora tutti i file
$processed = 0
$failed = 0
$skipped = 0

foreach ($item in $analysisResults) {
if ($item.Type -eq "NON_SCREEN") {
Write-Host "`n   ⏭️  Skipped: $($item.File.Name) (non è uno screen)" -ForegroundColor Gray
$skipped++
continue
}

if ($null -eq $item.Config) {
Write-Host "`n   ⚠️  Skipped: $($item.File.Name) (nessuna configurazione per tipo $($item.Type))" -ForegroundColor Yellow
$skipped++
continue
}

$result = Update-DartFile -File $item.File -ScreenType $item.Type -Config $item.Config
if ($result) {
$processed++
} else {
$failed++
}
}

# ========== REPORT FINALE ==========
Write-Host "`n" + "="*60 -ForegroundColor Cyan
Write-Host "📋 REPORT FINALE IMPLEMENTAZIONE" -ForegroundColor Cyan
Write-Host "="*60 -ForegroundColor Cyan

Write-Host "✅ File elaborati con successo: $processed" -ForegroundColor Green
Write-Host "❌ File con errori: $failed" -ForegroundColor $(if ($failed -gt 0) { "Red" } else { "Gray" })
Write-Host "⏭️  File saltati: $skipped" -ForegroundColor Yellow
Write-Host "📊 File totali analizzati: $($analysisResults.Count)" -ForegroundColor Cyan

Write-Host "`n💾 Backup location: $backupDir" -ForegroundColor Magenta

# ========== SUGGERIMENTI POST-IMPLEMENTAZIONE ==========
Write-Host "`n" + "="*60 -ForegroundColor Cyan
Write-Host "🎯 PROSSIMI PASSI E VERIFICHE" -ForegroundColor Cyan
Write-Host "="*60 -ForegroundColor Cyan

Write-Host "1️⃣  VERIFICA IMPORTS:" -ForegroundColor White
Write-Host "   Controlla che ogni file abbia: import '../widgets/custom_app_bar.dart';" -ForegroundColor Gray

Write-Host "`n2️⃣  COMPILAZIONE TEST:" -ForegroundColor White
Write-Host "   Esegui: flutter pub get" -ForegroundColor Gray
Write-Host "   Poi: flutter analyze" -ForegroundColor Gray

Write-Host "`n3️⃣  TEST APP:" -ForegroundColor White
Write-Host "   Avvia l'app: flutter run" -ForegroundColor Gray
Write-Host "   Verifica che ogni screen mostri correttamente la CustomAppBar" -ForegroundColor Gray

Write-Host "`n4️⃣  EVENTUALI MANUAL FIX:" -ForegroundColor White
Write-Host "   Se alcuni screen non funzionano, usa i backup in:" -ForegroundColor Gray
Write-Host "   $backupDir" -ForegroundColor Gray

Write-Host "`n5️⃣  MODIFICHE MANUALI NECESSARIE:" -ForegroundColor Yellow
Write-Host "   • main_screen.dart (se usi navbar)" -ForegroundColor Gray
Write-Host "   • Altri screen non rilevati automaticamente" -ForegroundColor Gray

# ========== CREA FILE DI CONFIGURAZIONE ==========
Write-Host "`n📁 Creazione file di configurazione dell'implementazione..." -ForegroundColor Magenta

$configReport = @"
IMPLEMENTAZIONE CUSTOM APP BAR - REPORT
=======================================
Data: $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')
Progetto: $ProjectPath

FILE MODIFICATI:
$(($analysisResults | Where-Object { $_.Type -ne "NON_SCREEN" } | ForEach-Object {
"• $($_.File.Name) [$($_.Type)]"
}) -join "`n")

CONFIGURAZIONI APPLICATE:
$($ScreenTypeConfigs.Keys | ForEach-Object {
$config = $ScreenTypeConfigs[$_]
"• $_: $($config.ScreenName) [$($config.Type)]"
} -join "`n")

BACKUP: $backupDir
STATISTICHE: Successo=$processed, Errori=$failed, Saltati=$skipped

NOTE:
- I backup originali sono disponibili nella cartella sopra indicata
- Verificare manualmente main_screen.dart e altri screen non standard
"@

$configReport | Out-File "$backupDir\IMPLEMENTATION_REPORT.txt" -Encoding UTF8
Write-Host "✅ Report salvato in: $backupDir\IMPLEMENTATION_REPORT.txt" -ForegroundColor Green

Write-Host "`n🎉 IMPLEMENTAZIONE COMPLETATA!" -ForegroundColor Green
Write-Host "   Ora puoi verificare le modifiche e testare l'app." -ForegroundColor White