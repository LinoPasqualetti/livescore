# ============================================
# GENERATE UML REPORT - CORRETTO
# UML-Report-Fixed.ps1
# ============================================

$projectPath = "C:\LiveScore"
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$outputDir = "$projectPath\uml_analysis_$timestamp"

# Crea directory output
New-Item -ItemType Directory -Path $outputDir -Force | Out-Null

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  LIVE SCORE UML ANALYSIS" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

# 1. Genera diagramma UML con dcdg
Write-Host "`n[1/3] Generating PlantUML diagram..." -ForegroundColor Yellow

$pumlFile = "$outputDir\architecture.puml"
dcdg -o $pumlFile -p "$projectPath"

if (Test-Path $pumlFile) {
    $content = Get-Content $pumlFile -Raw
    $classCount = ([regex]::Matches($content, 'class\s+"[^"]+"')).Count
    Write-Host "âœ… Diagram generated with $classCount classes" -ForegroundColor Green
} else {
    Write-Host "âŒ Failed to generate UML diagram" -ForegroundColor Red
    exit 1
}

# 2. Analizza la struttura
Write-Host "`n[2/3] Analyzing project structure..." -ForegroundColor Yellow

# Estrai le classi
$classMatches = [regex]::Matches($content, 'class\s+"([^"]+)"')
$screens = @()
$widgets = @()
$states = @()
$services = @()
$models = @()

foreach ($match in $classMatches) {
    $fullName = $match.Groups[1].Value
    $className = ($fullName -split '::')[-1]

    if ($className -match "Screen$") {
        $screens += $className
    }
    elseif ($className -match "State$") {
        $states += $className
    }
    elseif ($className -match "Widget$") {
        $widgets += $className
    }
    elseif ($className -match "(Service|Provider|Repository|Bloc)$") {
        $services += $className
    }
    elseif ($className -match "(Model|Data|Entity)$") {
        $models += $className
    }
}

# 3. Genera report HTML
Write-Host "`n[3/3] Generating HTML report..." -ForegroundColor Yellow

$html = @"
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>LiveScore UML Analysis</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 40px; background: #f5f5f5; }
        .container { max-width: 1200px; margin: 0 auto; background: white; padding: 30px; border-radius: 10px; box-shadow: 0 5px 15px rgba(0,0,0,0.1); }
        h1 { color: #2a5298; border-bottom: 2px solid #2a5298; padding-bottom: 10px; }
        .stats { display: grid; grid-template-columns: repeat(5, 1fr); gap: 20px; margin: 30px 0; }
        .stat-card { background: #f8f9fa; padding: 20px; border-radius: 8px; text-align: center; }
        .stat-number { font-size: 2em; font-weight: bold; color: #2a5298; }
        .category { margin: 30px 0; }
        .class-list { list-style: none; padding: 0; }
        .class-item { background: #f8f9fa; margin: 5px 0; padding: 10px; border-left: 4px solid #2a5298; }
        .download-btn { display: inline-block; background: #2a5298; color: white; padding: 10px 20px; text-decoration: none; border-radius: 5px; margin: 10px 5px; }
        .preview { background: #f5f5f5; padding: 15px; border-radius: 5px; font-family: monospace; font-size: 0.9em; white-space: pre-wrap; max-height: 300px; overflow-y: auto; }
    </style>
</head>
<body>
    <div class="container">
        <h1>ðŸ—ï¸ LiveScore Architecture Analysis</h1>
        <p>Generated on $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')</p>

        <div class="stats">
            <div class="stat-card">
                <div class="stat-number">$classCount</div>
                <div>Total Classes</div>
            </div>
            <div class="stat-card">
                <div class="stat-number">$($screens.Count)</div>
                <div>Screens</div>
            </div>
            <div class="stat-card">
                <div class="stat-number">$($states.Count)</div>
                <div>State Classes</div>
            </div>
            <div class="stat-card">
                <div class="stat-number">$($widgets.Count)</div>
                <div>Widgets</div>
            </div>
            <div class="stat-card">
                <div class="stat-number">$(($services.Count + $models.Count))</div>
                <div>Services/Models</div>
            </div>
        </div>

        <div class="category">
            <h2>ðŸ“± Screens ($($screens.Count))</h2>
            <ul class="class-list">
$(foreach ($screen in $screens) { "<li class='class-item'>$screen</li>" })
            </ul>
        </div>

        <div class="category">
            <h2>ðŸ§© Widgets ($($widgets.Count))</h2>
            <ul class="class-list">
$(foreach ($widget in $widgets) { "<li class='class-item'>$widget</li>" })
            </ul>
        </div>

        <div class="category">
            <h2>ðŸ”„ State Classes ($($states.Count))</h2>
            <ul class="class-list">
$(foreach ($state in $states) { "<li class='class-item'>$state</li>" })
            </ul>
        </div>

        <h2>ðŸ“ Generated Files</h2>
        <p>
            <a href="file:///$pumlFile" class="download-btn" download>ðŸ“¥ Download PlantUML Diagram</a>
            <a href="https://www.planttext.com/" class="download-btn" target="_blank">ðŸŒ Open in PlantText</a>
        </p>

        <h3>UML Preview:</h3>
        <div class="preview">
$(Get-Content $pumlFile -First 30 | ForEach-Object { [System.Security.SecurityElement]::Escape($_) })
...
[Full diagram available for download]
        </div>

        <h3>How to View the Diagram:</h3>
        <ol>
            <li>Go to <a href="https://www.planttext.com/" target="_blank">PlantText.com</a></li>
            <li>Open the file: $pumlFile</li>
            <li>Copy and paste the content into the online editor</li>
            <li>Click "View Diagram"</li>
        </ol>

        <p style="margin-top: 40px; color: #666; font-size: 0.9em;">
            Generated by dcdg & PowerShell â€¢ $(Get-Date -Format 'yyyy')
        </p>
    </div>
</body>
</html>
"@

$htmlFile = "$outputDir\report.html"
$html | Out-File $htmlFile -Encoding UTF8

# 4. Mostra risultati
Write-Host "`n" + "="*50 -ForegroundColor Green
Write-Host "ðŸ“Š ANALYSIS RESULTS" -ForegroundColor Green
Write-Host "="*50 -ForegroundColor Green

Write-Host "ðŸ“ Output Directory: $outputDir" -ForegroundColor Cyan
Write-Host "ðŸ“„ PlantUML Diagram: $pumlFile" -ForegroundColor White
Write-Host "ðŸŒ HTML Report: $htmlFile" -ForegroundColor White

Write-Host "`nðŸ“ˆ STATISTICS:" -ForegroundColor Yellow
Write-Host "â€¢ Total Classes: $classCount" -ForegroundColor Gray
Write-Host "â€¢ Screens: $($screens.Count)" -ForegroundColor Gray
Write-Host "â€¢ Widgets: $($widgets.Count)" -ForegroundColor Gray
Write-Host "â€¢ State Classes: $($states.Count)" -ForegroundColor Gray
Write-Host "â€¢ Services/Models: $(($services.Count + $models.Count))" -ForegroundColor Gray

Write-Host "`nðŸ”— Quick Actions:" -ForegroundColor Cyan
Write-Host "1. Open report: Start-Process `"$htmlFile`"" -ForegroundColor White
Write-Host "2. View UML online: https://www.planttext.com/" -ForegroundColor White

# Apri il report
Start-Process $htmlFile
