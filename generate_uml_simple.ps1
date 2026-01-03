# Salva come: C:\livescore\generate_uml_fixed.ps1
# COPIA TUTTO QUESTO CONTENUTO NEL FILE

Write-Host "=== LIVESCORE UML GENERATOR ===" -ForegroundColor Cyan
Write-Host "Percorso progetto: C:\livescore" -ForegroundColor Green

# Imposta variabili
$projectPath = "C:\livescore"
$outputDir = "C:\livescore_uml_output"

# Crea directory output
New-Item -Path $outputDir -ItemType Directory -Force | Out-Null

# Verifica che il progetto esista
if (-not (Test-Path $projectPath)) {
    Write-Host "ERRORE: C:\livescore non trovato!" -ForegroundColor Red
    exit 1
}

Write-Host "Analisi progetto in corso..." -ForegroundColor Yellow

# Analizza struttura lib/
$libPath = "$projectPath\lib"
if (-not (Test-Path $libPath)) {
    Write-Host "ERRORE: Cartella 'lib' non trovata" -ForegroundColor Red
    Get-ChildItem $projectPath | Format-Table Name
    exit 1
}

# Conta file Dart
$dartFiles = Get-ChildItem -Path $libPath -Recurse -Filter "*.dart" -File
Write-Host "Trovati $($dartFiles.Count) file .dart" -ForegroundColor Green

# Analizza le classi principali
$classes = @()
foreach ($file in $dartFiles) {
    try {
        $content = Get-Content $file.FullName -Raw -ErrorAction Stop
        
        # Cerca classi
        $classMatches = [regex]::Matches($content, "class\s+(\w+)(?:\s+extends\s+(\w+))?")
        
        foreach ($match in $classMatches) {
            $classInfo = @{
                Name = $match.Groups[1].Value
                File = $file.Name
                Path = $file.FullName.Replace($projectPath, "").TrimStart('\')
                Extends = if ($match.Groups[2].Success) { $match.Groups[2].Value } else { $null }
                IsWidget = $content -match "extends.*Widget"
                IsStateful = $content -match "StatefulWidget"
                IsStateless = $content -match "StatelessWidget"
                Properties = @()
            }
            
            # Cerca proprietà semplici
            $propMatches = [regex]::Matches($content, "(\w+)\s+(\w+)\s*;")
            foreach ($propMatch in $propMatches) {
                $classInfo.Properties += @{
                    Type = $propMatch.Groups[1].Value
                    Name = $propMatch.Groups[2].Value
                }
            }
            
            $classes += $classInfo
        }
    }
    catch {
        Write-Host "  Attenzione: Errore lettura $($file.Name)" -ForegroundColor Yellow
    }
}

Write-Host "Analizzate $($classes.Count) classi" -ForegroundColor Green

# Salva analisi JSON
$analysis = @{
    Project = "Livescore"
    Path = $projectPath
    AnalysisDate = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    TotalDartFiles = $dartFiles.Count
    TotalClasses = $classes.Count
    Classes = $classes
}

$analysis | ConvertTo-Json -Depth 5 | Out-File "$outputDir\livescore_analysis.json" -Encoding UTF8
Write-Host "Analisi salvata: $outputDir\livescore_analysis.json" -ForegroundColor Cyan

# Genera PlantUML SEMPLICE - VERSIONE CORRETTA
Write-Host "`nGenerazione diagramma PlantUML..." -ForegroundColor Yellow

$puml = @"
@startuml
title Livescore Flutter Application

' Classes
"@

# Aggiungi tutte le classi
foreach ($class in $classes) {
    $puml += "class $($class.Name)`n"
}

# Aggiungi relazioni (extends)
foreach ($class in $classes | Where-Object { $_.Extends }) {
    $puml += "$($class.Name) --|> $($class.Extends)`n"
}

$puml += "@enduml"

$puml | Out-File "$outputDir\livescore_diagram.puml" -Encoding UTF8
Write-Host "PlantUML generato: $outputDir\livescore_diagram.puml" -ForegroundColor Cyan

# Genera XMI per Enterprise Architect
Write-Host "`nGenerazione XMI per Enterprise Architect..." -ForegroundColor Yellow

$xmi = @"
<?xml version="1.0" encoding="UTF-8"?>
<XMI xmi:version="2.1" xmlns:uml="http://www.omg.org/spec/UML/20131001">
  <uml:Model xmi:id="EAID_MODEL_LIVESCORE" name="LivescoreApp">
    <packagedElement xmi:type="uml:Package" xmi:id="EAID_PKG_MAIN" name="Livescore">
"@

foreach ($class in $classes) {
    $classId = "EAID_CLS_" + [guid]::NewGuid().ToString("N").Substring(0, 8).ToUpper()
    
    $xmi += @"
      <packagedElement xmi:type="uml:Class" xmi:id="$classId" name="$($class.Name)">
        <ownedComment xmi:type="uml:Comment" xmi:id="EAID_CMT_$classId" body="DartClass"/>
      </packagedElement>
"@
}

$xmi += @"
    </packagedElement>
  </uml:Model>
</XMI>
"@

$xmi | Out-File "$outputDir\livescore_model.xmi" -Encoding UTF8
Write-Host "XMI generato: $outputDir\livescore_model.xmi" -ForegroundColor Cyan

# Crea semplice report
Write-Host "`nGenerazione report..." -ForegroundColor Yellow

$report = @"
LIVESCORE UML ANALYSIS
======================
Project: Livescore
Path: $projectPath
Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')

STATISTICS:
- Dart Files: $($dartFiles.Count)
- Classes Found: $($classes.Count)

TOP CLASSES:
$(foreach ($class in $classes | Select-Object -First 10) {
    "  - $($class.Name) (in $($class.File))"
})

GENERATED FILES:
1. $outputDir\livescore_analysis.json
2. $outputDir\livescore_diagram.puml
3. $outputDir\livescore_model.xmi

HOW TO USE:
1. Enterprise Architect: Import $outputDir\livescore_model.xmi
2. PlantUML: Use $outputDir\livescore_diagram.puml
======================
"@

$report | Out-File "$outputDir\report.txt" -Encoding UTF8

# Mostra risultati
Write-Host "`n" + "="*50 -ForegroundColor Green
Write-Host "ANALISI COMPLETATA!" -ForegroundColor Green
Write-Host "="*50 -ForegroundColor Green

Write-Host "`nOutput generato in: $outputDir" -ForegroundColor Yellow
Get-ChildItem $outputDir | Format-Table Name, @{Label="Size"; Expression={"{0:N0} KB" -f ($_.Length/1KB)}}

Write-Host "`nProssimi passi:" -ForegroundColor Cyan
Write-Host "1. Per EA: Importa $outputDir\livescore_model.xmi" -ForegroundColor White
Write-Host "2. Per diagramma: Usa plantuml.com" -ForegroundColor White