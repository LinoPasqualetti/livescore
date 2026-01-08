# ============================================
# UML ANALYZER FINAL - VERSIONE CORRETTA
# ============================================

param(
    [switch]$Quick,
    [switch]$Open,
    [string]$OutputName = "uml_analysis"
)

# Funzione per mostrare header
function Show-Header {
    Clear-Host
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "  🏗️  LIVE SCORE UML ANALYZER" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "Versione 2.0 | $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')" -ForegroundColor Gray
    Write-Host ""
}

# Funzione per verificare dipendenze
function Test-Dependencies {
    Write-Host "[1/4] Verifica dipendenze..." -ForegroundColor Yellow

    # Verifica se siamo in C:\LiveScore
    if ($pwd.Path -ne "C:\LiveScore") {
        Write-Host "  ⚠️  Non sei in C:\LiveScore" -ForegroundColor Yellow
        Set-Location "C:\LiveScore"
        Write-Host "  ✅ Spostato in C:\LiveScore" -ForegroundColor Green
    }

    # Verifica pubspec.yaml
    if (-not (Test-Path "pubspec.yaml")) {
        Write-Host "  ❌ File pubspec.yaml non trovato!" -ForegroundColor Red
        return $false
    }
    Write-Host "  ✅ Progetto Flutter trovato" -ForegroundColor Green

    # Verifica dcdg
    if (-not (Get-Command dcdg -ErrorAction SilentlyContinue)) {
        Write-Host "  ⚠️  dcdg non installato" -ForegroundColor Yellow
        Write-Host "  📦 Installazione dcdg..." -ForegroundColor Gray
        flutter pub global activate dcdg
        Write-Host "  ✅ dcdg installato" -ForegroundColor Green
    } else {
        Write-Host "  ✅ dcdg trovato" -ForegroundColor Green
    }

    return $true
}

# Funzione per generare UML
function Generate-UML {
    param(
        [string]$OutputDir,
        [switch]$Simple
    )

    Write-Host "`n[2/4] Generazione diagramma UML..." -ForegroundColor Yellow

    $pumlFile = "$OutputDir\architecture.puml"

    if ($Simple) {
        # Genera diagramma semplice
        Write-Host "  🎯 Genero diagramma semplificato..." -ForegroundColor Gray
        dcdg -o $pumlFile -p "C:\LiveScore" --exclude "test" --exclude "generated"
    } else {
        # Genera diagramma completo
        Write-Host "  📊 Genero diagramma completo..." -ForegroundColor Gray
        dcdg -o $pumlFile -p "C:\LiveScore"
    }

    if (Test-Path $pumlFile) {
        $content = Get-Content $pumlFile -Raw
        $classCount = ([regex]::Matches($content, 'class\s+"[^"]+"')).Count
        Write-Host "  ✅ Diagramma generato con $classCount classi" -ForegroundColor Green
        return $true
    } else {
        Write-Host "  ❌ Errore generazione diagramma" -ForegroundColor Red
        return $false
    }
}

# Funzione per analizzare struttura
function Analyze-Structure {
    param([string]$PumlFile)

    Write-Host "`n[3/4] Analisi struttura..." -ForegroundColor Yellow

    if (-not (Test-Path $PumlFile)) {
        Write-Host "  ⚠️  File UML non trovato per analisi" -ForegroundColor Yellow
        return
    }

    $content = Get-Content $PumlFile -Raw

    # Estrai statistiche
    $screens = ([regex]::Matches($content, 'class\s+"[^"]+Screen"')).Count
    $states = ([regex]::Matches($content, 'class\s+"[^"]+State"')).Count
    $widgets = ([regex]::Matches($content, 'class\s+"[^"]+Widget"')).Count
    $totalClasses = ([regex]::Matches($content, 'class\s+"[^"]+"')).Count

    Write-Host "  📈 Statistiche progetto:" -ForegroundColor Gray
    Write-Host "    • Classi totali: $totalClasses" -ForegroundColor Gray
    Write-Host "    • Screen: $screens" -ForegroundColor Gray
    Write-Host "    • State: $states" -ForegroundColor Gray
    Write-Host "    • Widget: $widgets" -ForegroundColor Gray

    return @{
        Total = $totalClasses
        Screens = $screens
        States = $states
        Widgets = $widgets
    }
}

# Funzione per generare report
function Generate-Report {
    param(
        [string]$OutputDir,
        [hashtable]$Stats
    )

    Write-Host "`n[4/4] Generazione report..." -ForegroundColor Yellow

    # Crea report HTML semplice
    $html = @"
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>LiveScore UML Analysis</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 40px; background: #f5f5f5; }
        .container { max-width: 800px; margin: 0 auto; background: white; padding: 30px; border-radius: 10px; box-shadow: 0 5px 15px rgba(0,0,0,0.1); }
        h1 { color: #2a5298; border-bottom: 2px solid #2a5298; padding-bottom: 10px; }
        .stats { display: grid; grid-template-columns: repeat(4, 1fr); gap: 20px; margin: 30px 0; }
        .stat-card { background: #f8f9fa; padding: 20px; border-radius: 8px; text-align: center; }
        .stat-number { font-size: 2em; font-weight: bold; color: #2a5298; }
        .action-btn { display: inline-block; background: #2a5298; color: white; padding: 10px 20px; text-decoration: none; border-radius: 5px; margin: 10px 5px; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🏗️ LiveScore UML Analysis</h1>
        <p>Generated on $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')</p>

        <div class="stats">
            <div class="stat-card">
                <div class="stat-number">$($Stats.Total)</div>
                <div>Total Classes</div>
            </div>
            <div class="stat-card">
                <div class="stat-number">$($Stats.Screens)</div>
                <div>Screens</div>
            </div>
            <div class="stat-card">
                <div class="stat-number">$($Stats.States)</div>
                <div>State Classes</div>
            </div>
            <div class="stat-card">
                <div class="stat-number">$($Stats.Widgets)</div>
                <div>Widgets</div>
            </div>
        </div>

        <h2>📁 Generated Files</h2>
        <p>
            <a href="file:///$OutputDir\architecture.puml" class="action-btn" download>📥 Download UML Diagram</a>
            <a href="https://www.planttext.com/" class="action-btn" target="_blank">🌐 Open in PlantText</a>
        </p>

        <h3>How to View the Diagram:</h3>
        <ol>
            <li>Go to <a href="https://www.planttext.com/" target="_blank">PlantText.com</a></li>
            <li>Open the file: $OutputDir\architecture.puml</li>
            <li>Copy and paste the content</li>
            <li>Click "View Diagram"</li>
        </ol>

        <p style="margin-top: 40px; color: #666; font-size: 0.9em;">
            Generated by LiveScore UML Analyzer • $(Get-Date -Format 'yyyy')
        </p>
    </div>
</body>
</html>
"@

    $htmlFile = "$OutputDir\report.html"
    $html | Out-File $htmlFile -Encoding UTF8
    Write-Host "  ✅ Report generato: $htmlFile" -ForegroundColor Green

    return $htmlFile
}

# ========== MAIN EXECUTION ==========
Show-Header

# Verifica se aprire risultati esistenti
if ($Open) {
    $reports = Get-ChildItem "C:\LiveScore\uml_analysis_*" -Directory | Sort-Object LastWriteTime -Descending
    if ($reports.Count -gt 0) {
        $latest = $reports[0]
        Write-Host "📂 Apertura ultimo report..." -ForegroundColor Yellow
        Start-Process "$latest\report.html"
        exit 0
    } else {
        Write-Host "❌ Nessun report trovato" -ForegroundColor Red
    }
}

# Verifica dipendenze
if (-not (Test-Dependencies)) {
    Write-Host "`n❌ Impossibile continuare. Verifica le dipendenze." -ForegroundColor Red
    Read-Host "`nPremi Enter per uscire"
    exit 1
}

# Crea directory output
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$outputDir = "C:\LiveScore\uml_$($OutputName)_$timestamp"
New-Item -ItemType Directory -Path $outputDir -Force | Out-Null

# Genera UML
$success = Generate-UML -OutputDir $outputDir -Simple:$Quick
if (-not $success) {
    Write-Host "`n❌ Errore durante la generazione UML" -ForegroundColor Red
    Read-Host "`nPremi Enter per uscire"
    exit 1
}

# Analizza struttura
$stats = Analyze-Structure -PumlFile "$outputDir\architecture.puml"

# Genera report
$reportFile = Generate-Report -OutputDir $outputDir -Stats $stats

# Mostra risultati
Write-Host "`n" + "="*50 -ForegroundColor Green
Write-Host "✅ ANALISI COMPLETATA!" -ForegroundColor Green
Write-Host "="*50 -ForegroundColor Green

Write-Host "`n📁 RISULTATI:" -ForegroundColor Cyan
Write-Host "• Diagramma UML: $outputDir\architecture.puml" -ForegroundColor White
Write-Host "• Report HTML: $reportFile" -ForegroundColor White
Write-Host "• Directory: $outputDir" -ForegroundColor White

Write-Host "`n🔗 AZIONI RAPIDE:" -ForegroundColor Yellow
Write-Host "1. Apri report: Start-Process `"$reportFile`"" -ForegroundColor White
Write-Host "2. Visualizza UML: https://www.planttext.com/" -ForegroundColor White
Write-Host "3. Copia comando: Get-Content `"$outputDir\architecture.puml`" | clip" -ForegroundColor White

# Apri il report
Start-Process $reportFile

Write-Host "`n🎯 Per usare:" -ForegroundColor Magenta
Write-Host "• Analisi rapida: .\UML-Analyzer-Final.ps1 -Quick" -ForegroundColor Gray
Write-Host "• Apri ultimo: .\UML-Analyzer-Final.ps1 -Open" -ForegroundColor Gray
Write-Host "• Analisi completa: .\UML-Analyzer-Final.ps1" -ForegroundColor Gray

Read-Host "`nPremi Enter per chiudere"