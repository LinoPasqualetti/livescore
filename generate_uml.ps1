# Salva come: C:\livescore\generate_uml.ps1
# Oppure in qualsiasi cartella, poi esegui da lì

Write-Host "=== LIVESCORE UML GENERATOR ===" -ForegroundColor Cyan
Write-Host "Percorso progetto: C:\livescore" -ForegroundColor Green

# Imposta variabili
$projectPath = "C:\livescore"
$outputDir = "C:\livescore_uml_output"

# Crea directory output
New-Item -Path $outputDir -ItemType Directory -Force | Out-Null

# Verifica che il progetto esista
if (-not (Test-Path $projectPath)) {
    Write-Host "❌ ERRORE: C:\livescore non trovato!" -ForegroundColor Red
    exit 1
}

Write-Host "Analisi progetto in corso..." -ForegroundColor Yellow

# Analizza struttura lib/
$libPath = "$projectPath\lib"
if (-not (Test-Path $libPath)) {
    Write-Host "❌ Cartella 'lib' non trovata in C:\livescore" -ForegroundColor Red
    Write-Host "Struttura trovata:" -ForegroundColor Yellow
    Get-ChildItem $projectPath | Format-Table Name
    exit 1
}

# Conta file Dart
$dartFiles = Get-ChildItem -Path $libPath -Recurse -Filter "*.dart" -File
Write-Host "✅ Trovati $($dartFiles.Count) file .dart" -ForegroundColor Green

# Analizza le classi principali
$classes = @()
foreach ($file in $dartFiles) {
    $content = Get-Content $file.FullName -Raw -ErrorAction SilentlyContinue
    
    # Cerca classi
    $classMatches = [regex]::Matches($content, "class\s+(\w+)(?:\s+extends\s+(\w+))?(?:\s+with\s+([\w\s,]+))?")
    
    foreach ($match in $classMatches) {
        $classInfo = @{
            Name = $match.Groups[1].Value
            File = $file.Name
            Path = $file.FullName.Replace($projectPath, "").TrimStart('\')
            Extends = if ($match.Groups[2].Success) { $match.Groups[2].Value } else { $null }
            Mixins = if ($match.Groups[3].Success) { $match.Groups[3].Value.Split(',') } else { @() }
            IsWidget = $content -match "extends.*Widget"
            IsStateful = $content -match "StatefulWidget"
            IsStateless = $content -match "StatelessWidget"
        }
        
        # Cerca proprietà
        $propertyMatches = [regex]::Matches($content, "(\w+)\s+(\w+)\s*;")
        $classInfo.Properties = @()
        foreach ($propMatch in $propertyMatches) {
            $classInfo.Properties += @{
                Type = $propMatch.Groups[1].Value
                Name = $propMatch.Groups[2].Value
            }
        }
        
        $classes += $classInfo
    }
}

Write-Host "✅ Analizzate $($classes.Count) classi" -ForegroundColor Green

# Salva analisi JSON
$analysis = @{
    Project = "Livescore"
    Path = $projectPath
    AnalysisDate = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    TotalDartFiles = $dartFiles.Count
    TotalClasses = $classes.Count
    Classes = $classes
}

$analysis | ConvertTo-Json -Depth 10 | Out-File "$outputDir\livescore_analysis.json" -Encoding UTF8
Write-Host "📊 Analisi salvata: $outputDir\livescore_analysis.json" -ForegroundColor Cyan

# Genera PlantUML
Write-Host "`nGenerazione diagramma PlantUML..." -ForegroundColor Yellow

$puml = @"
@startuml
title Livescore Flutter Application
left to right direction
skinparam classAttributeIconSize 0
skinparam shadowing false

' Define colors and stereotypes
skinparam class {
    BackgroundColor<<Widget>> #FFF9C4
    BackgroundColor<<Screen>> #FFECB3
    BackgroundColor<<Model>> #E3F2FD
    BackgroundColor<<Service>> #E8F5E9
    BackgroundColor<<Repository>> #F3E5F5
    BorderColor Black
    ArrowColor #666666
}

' Classes by category
"@

# Organizza per tipo
$widgets = $classes | Where-Object { $_.IsWidget -or $_.File -match "(screen|page|widget)" }
$models = $classes | Where-Object { $_.File -match "(model|entity|dto)" }
$services = $classes | Where-Object { $_.File -match "(service|provider|repository|bloc)" }

# Aggiungi widgets
if ($widgets.Count -gt 0) {
    $puml += "package `"Widgets & Screens`" {`n"
    foreach ($widget in $widgets) {
        $stereotype = "Widget"
        if ($widget.IsStateful) { $stereotype = "StatefulWidget" }
        elseif ($widget.IsStateless) { $stereotype = "StatelessWidget" }
        elseif ($widget.File -match "screen|page") { $stereotype = "Screen" }
        
        $puml += "  class `"$($widget.Name)`" <<$stereotype>>`n"
    }
    $puml += "}`n"
}

# Aggiungi models
if ($models.Count -gt 0) {
    $puml += "package `"Models`" {`n"
    foreach ($model in $models) {
        $puml += "  class `"$($model.Name)`" <<Model>>`n"
    }
    $puml += "}`n"
}

# Aggiungi services
if ($services.Count -gt 0) {
    $puml += "package `"Services`" {`n"
    foreach ($service in $services) {
        $puml += "  class `"$($service.Name)`" <<Service>>`n"
    }
    $puml += "}`n"
}

# Aggiungi relazioni (extends)
$puml += "`n' Relationships (Inheritance)`n"
foreach ($class in $classes | Where-Object { $_.Extends }) {
    $puml += "`"$($class.Name)`" --|> `"$($class.Extends)`"`n"
}

$puml += "`n@enduml"

$puml | Out-File "$outputDir\livescore_diagram.puml" -Encoding UTF8
Write-Host "📐 PlantUML generato: $outputDir\livescore_diagram.puml" -ForegroundColor Cyan

# Converti in PNG se PlantUML è installato
if (Get-Command plantuml -ErrorAction SilentlyContinue) {
    plantuml "$outputDir\livescore_diagram.puml"
    Write-Host "🖼️  PNG generato automaticamente" -ForegroundColor Green
}

# Genera XMI per Enterprise Architect
Write-Host "`nGenerazione XMI per Enterprise Architect..." -ForegroundColor Yellow

$xmi = Generate-XMI -Classes $classes
$xmi | Out-File "$outputDir\livescore_model.xmi" -Encoding UTF8
Write-Host "🏗️  XMI generato: $outputDir\livescore_model.xmi" -ForegroundColor Cyan

# Crea report HTML
Write-Host "`nGenerazione report HTML..." -ForegroundColor Yellow
Generate-HTMLReport -Analysis $analysis -OutputDir $outputDir

Write-Host "`n" + "="*50 -ForegroundColor Green
Write-Host "✅ ANALISI COMPLETATA CON SUCCESSO!" -ForegroundColor Green
Write-Host "="*50 -ForegroundColor Green

Write-Host "`n📁 OUTPUT GENERATO IN: $outputDir" -ForegroundColor Yellow
Get-ChildItem $outputDir | Format-Table Name, @{Label="Size (KB)"; Expression={[math]::Round($_.Length/1KB, 2)}}, LastWriteTime

Write-Host "`n🎯 PROSSIMI PASSI:" -ForegroundColor Cyan
Write-Host "1. Apri Enterprise Architect" -ForegroundColor White
Write-Host "2. File → Import/Export → Import XML" -ForegroundColor White
Write-Host "3. Seleziona: $outputDir\livescore_model.xmi" -ForegroundColor White
Write-Host "4. Formato: XMI 2.1" -ForegroundColor White
Write-Host "`n5. Per diagramma: Usa PlantUML o plantuml.com" -ForegroundColor White

# Funzioni helper
function Generate-XMI {
    param($Classes)
    
    $xmi = @"
<?xml version="1.0" encoding="UTF-8"?>
<XMI xmi:version="2.1" 
     xmlns:uml="http://www.omg.org/spec/UML/20131001" 
     xmlns:xmi="http://www.omg.org/XMI">
     
  <XMI.documentation>
    <exporter>Livescore Dart Analyzer</exporter>
    <exporterVersion>1.0</exporterVersion>
    <exporterDate>$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')</exporterDate>
  </XMI.documentation>
  
  <uml:Model xmi:id="EAID_MODEL_LIVESCORE" name="LivescoreApp">
    <packagedElement xmi:type="uml:Package" xmi:id="EAID_PKG_MAIN" name="Livescore">
"@

    foreach ($class in $Classes) {
        $classId = "EAID_CLS_" + [guid]::NewGuid().ToString("N").Substring(0, 8).ToUpper()
        
        # Determina stereotype
        $stereotype = "DartClass"
        if ($class.IsWidget) { $stereotype = "DartWidget" }
        if ($class.File -match "screen|page") { $stereotype = "DartScreen" }
        if ($class.File -match "model") { $stereotype = "DartModel" }
        if ($class.File -match "service|repository") { $stereotype = "DartService" }
        
        $xmi += @"
      <packagedElement xmi:type="uml:Class" xmi:id="$classId" name="$($class.Name)">
        <ownedComment xmi:type="uml:Comment" xmi:id="EAID_CMT_$classId" body="$stereotype"/>
        <ownedAttribute xmi:type="uml:Property" xmi:id="EAID_SRC_$classId" name="sourceFile">
          <defaultValue xmi:type="uml:LiteralString" value="$($class.File)"/>
        </ownedAttribute>
"@

        # Aggiungi proprietà come attributi
        $propIndex = 0
        foreach ($prop in $class.Properties) {
            $propId = "EAID_ATTR_${classId}_$propIndex"
            $xmi += @"
        <ownedAttribute xmi:type="uml:Property" xmi:id="$propId" name="$($prop.Name)" type="EAID_TYPE_$($prop.Type.ToUpper())"/>
"@
            $propIndex++
        }
        
        # Aggiungi relazione extends
        if ($class.Extends) {
            $xmi += @"
        <generalization xmi:type="uml:Generalization" xmi:id="EAID_GEN_$classId">
          <general xmi:idref="EAID_CLS_$($class.Extends)"/>
        </generalization>
"@
        }
        
        $xmi += "      </packagedElement>`n"
    }
    
    $xmi += @"
    </packagedElement>
  </uml:Model>
</XMI>
"@
    
    return $xmi
}

function Generate-HTMLReport {
    param($Analysis, $OutputDir)
    
    $html = @"
<!DOCTYPE html>
<html lang="it">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Livescore UML Analysis</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; line-height: 1.6; color: #333; background: #f5f5f5; padding: 20px; }
        .container { max-width: 1200px; margin: 0 auto; background: white; border-radius: 10px; box-shadow: 0 0 20px rgba(0,0,0,0.1); padding: 30px; }
        header { text-align: center; margin-bottom: 40px; padding-bottom: 20px; border-bottom: 2px solid #4CAF50; }
        h1 { color: #2c3e50; font-size: 2.5em; margin-bottom: 10px; }
        .subtitle { color: #7f8c8d; font-size: 1.2em; }
        .stats-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(250px, 1fr)); gap: 20px; margin: 30px 0; }
        .stat-card { background: linear-gradient(135deg, #667eea 0%, #764ba2 100%); color: white; padding: 25px; border-radius: 10px; text-align: center; }
        .stat-number { font-size: 2.5em; font-weight: bold; display: block; }
        .stat-label { font-size: 1.1em; opacity: 0.9; }
        .section { margin: 40px 0; }
        h2 { color: #3498db; border-left: 5px solid #3498db; padding-left: 15px; margin: 25px 0; }
        .class-table { width: 100%; border-collapse: collapse; margin: 20px 0; }
        .class-table th { background: #2c3e50; color: white; padding: 12px; text-align: left; }
        .class-table td { padding: 10px 12px; border-bottom: 1px solid #ddd; }
        .class-table tr:hover { background: #f9f9f9; }
        .badge { display: inline-block; padding: 3px 8px; border-radius: 12px; font-size: 0.8em; font-weight: bold; }
        .badge-widget { background: #FFEB3B; color: #333; }
        .badge-model { background: #2196F3; color: white; }
        .badge-service { background: #4CAF50; color: white; }
        .files-list { background: #f8f9fa; border-radius: 8px; padding: 20px; margin: 20px 0; }
        .file-item { padding: 8px 0; border-bottom: 1px solid #e9ecef; }
        .file-item:last-child { border-bottom: none; }
        .download-section { background: #e8f5e9; border-radius: 8px; padding: 25px; margin-top: 40px; text-align: center; }
        .btn { display: inline-block; background: #4CAF50; color: white; padding: 12px 30px; text-decoration: none; border-radius: 5px; margin: 10px; font-weight: bold; transition: all 0.3s; }
        .btn:hover { background: #45a049; transform: translateY(-2px); box-shadow: 0 5px 15px rgba(0,0,0,0.1); }
        footer { text-align: center; margin-top: 50px; padding-top: 20px; border-top: 1px solid #ddd; color: #7f8c8d; }
        .diagram-preview { text-align: center; margin: 30px 0; }
        .diagram-preview img { max-width: 100%; border: 1px solid #ddd; border-radius: 5px; }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <h1>📊 Livescore UML Analysis Report</h1>
            <p class="subtitle">Generated on $($Analysis.AnalysisDate)</p>
        </header>

        <div class="stats-grid">
            <div class="stat-card">
                <span class="stat-number">$($Analysis.TotalDartFiles)</span>
                <span class="stat-label">Dart Files</span>
            </div>
            <div class="stat-card">
                <span class="stat-number">$($Analysis.TotalClasses)</span>
                <span class="stat-label">Classes Found</span>
            </div>
            <div class="stat-card">
                <span class="stat-number">$($Analysis.Classes.Count)</span>
                <span class="stat-label">Analyzed Classes</span>
            </div>
            <div class="stat-card">
                <span class="stat-number">$($projectPath)</span>
                <span class="stat-label">Project Path</span>
            </div>
        </div>

        <div class="section">
            <h2>🏗️ Project Structure</h2>
            <p>Project analyzed: <strong>$($Analysis.Project)</strong></p>
            <p>Location: <code>$($Analysis.Path)</code></p>
        </div>

        <div class="section">
            <h2>📁 Classes Overview</h2>
            <table class="class-table">
                <thead>
                    <tr>
                        <th>Class Name</th>
                        <th>File</th>
                        <th>Type</th>
                        <th>Properties</th>
                        <th>Extends</th>
                    </tr>
                </thead>
                <tbody>
"@

    foreach ($class in $Analysis.Classes | Sort-Object Name) {
        $badge = ""
        if ($class.IsWidget) { $badge = '<span class="badge badge-widget">Widget</span>' }
        elseif ($class.File -match "model") { $badge = '<span class="badge badge-model">Model</span>' }
        elseif ($class.File -match "service|repository") { $badge = '<span class="badge badge-service">Service</span>' }
        
        $html += @"
                    <tr>
                        <td><strong>$($class.Name)</strong></td>
                        <td><code>$($class.File)</code></td>
                        <td>$badge</td>
                        <td>$($class.Properties.Count)</td>
                        <td>$(if($class.Extends){$class.Extends}else{'—'})</td>
                    </tr>
"@
    }

    $html += @"
                </tbody>
            </table>
        </div>

        <div class="section">
            <h2>📊 Class Categories</h2>
            <div class="files-list">
                <h3>Widgets & Screens ($($Analysis.Classes | Where-Object { $_.IsWidget -or $_.File -match "(screen|page|widget)" } | Measure-Object).Count)</h3>
"@

    foreach ($widget in $Analysis.Classes | Where-Object { $_.IsWidget -or $_.File -match "(screen|page|widget)" } | Sort-Object Name) {
        $html += "<div class='file-item'>🏗️ <strong>$($widget.Name)</strong> in <code>$($widget.File)</code></div>"
    }

    $html += @"
            </div>
        </div>

        <div class="download-section">
            <h2>📥 Generated Files</h2>
            <p>All files are available in: <code>$outputDir</code></p>
            <div>
                <a href="livescore_analysis.json" class="btn" download>Download Analysis JSON</a>
                <a href="livescore_diagram.puml" class="btn" download>Download PlantUML</a>
                <a href="livescore_model.xmi" class="btn" download>Download XMI (EA)</a>
            </div>
        </div>

        <div class="section">
            <h2>🎯 Next Steps</h2>
            <ol style="margin-left: 20px; line-height: 2;">
                <li><strong>Enterprise Architect:</strong> Import <code>livescore_model.xmi</code> via File → Import/Export → Import XML</li>
                <li><strong>PlantUML:</strong> Use <code>livescore_diagram.puml</code> with PlantUML tool or online viewer</li>
                <li><strong>Analysis:</strong> Review <code>livescore_analysis.json</code> for detailed project structure</li>
                <li><strong>Development:</strong> Use this UML as reference for code maintenance and documentation</li>
            </ol>
        </div>

        <footer>
            <p>Generated with PowerShell UML Generator • $(Get-Date -Format 'yyyy')</p>
            <p>Project: Livescore • Path: $($Analysis.Path)</p>
        </footer>
    </div>
</body>
</html>
"@

    $html | Out-File "$OutputDir\livescore_report.html" -Encoding UTF8
}