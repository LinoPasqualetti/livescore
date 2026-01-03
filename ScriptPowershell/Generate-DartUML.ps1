# Script: Generate-DartUML.ps1
param(
    [string]$ProjectPath = ".",
    [string]$OutputDir = "./UML_Output"
)

Write-Host "=== DART/FLUTTER UML GENERATOR ===" -ForegroundColor Cyan

# Funzione per installare e usare class_diagram
function Generate-WithClassDiagram {
    param($Path, $Output)

    Write-Host "Installo class_diagram..." -ForegroundColor Yellow
    flutter pub global activate class_diagram 2>&1 | Out-Null

    if ($LASTEXITCODE -eq 0) {
        Write-Host "Genero diagramma..." -ForegroundColor Green
        class_diagram generate $Path -o "$Output/diagram.puml" 2>&1

        if (Test-Path "$Output/diagram.puml") {
            Write-Host "✅ PlantUML generato: $Output/diagram.puml" -ForegroundColor Green
            return $true
        }
    }
    return $false
}

# Funzione per usare dcdg
function Generate-WithDCDG {
    param($Path, $Output)

    Write-Host "Installo dcdg..." -ForegroundColor Yellow
    flutter pub global activate dcdg 2>&1 | Out-Null

    if ($LASTEXITCODE -eq 0) {
        Write-Host "Genero diagramma dipendenze..." -ForegroundColor Green
        Set-Location $Path
        dcdg -o "$Output/dependencies.dot" 2>&1

        if (Test-Path "$Output/dependencies.dot") {
            # Converti DOT in PNG se Graphviz è installato
            if (Get-Command dot -ErrorAction SilentlyContinue) {
                dot -Tpng "$Output/dependencies.dot" -o "$Output/dependencies.png"
                Write-Host "✅ PNG generato: $Output/dependencies.png" -ForegroundColor Green
            }
            return $true
        }
    }
    return $false
}

# Funzione per analisi manuale se i tool falliscono
function Generate-ManualAnalysis {
    param($Path, $Output)

    Write-Host "Analisi manuale del codice..." -ForegroundColor Yellow

    $dartFiles = Get-ChildItem -Path $Path -Recurse -Filter "*.dart" |
                 Where-Object { $_.FullName -notlike "*test*" -and $_.FullName -notlike "*mock*" }

    $classes = @()
    foreach ($file in $dartFiles) {
        $content = Get-Content $file.FullName -Raw

        # Trova classi
        if ($content -match "class\s+(\w+)(?:\s+extends\s+(\w+))?(?:\s+with\s+([\w\s,]+))?") {
            $classInfo = @{
                Name = $matches[1]
                File = $file.Name
                Extends = if ($matches[2]) { $matches[2] } else { $null }
                Mixins = if ($matches[3]) { $matches[3].Split(',') } else { @() }
            }
            $classes += $classInfo
        }
    }

    # Genera PlantUML semplice
    $puml = @"
@startuml
title Dart Project Structure

skinparam classAttributeIconSize 0
skinparam shadowing false

"@

    foreach ($class in $classes) {
        $puml += "class $($class.Name) {`n"
        $puml += "  // From: $($class.File)`n"
        $puml += "}`n"

        if ($class.Extends) {
            $puml += "$($class.Name) --|> $($class.Extends)`n"
        }
    }

    $puml += "@enduml"

    $puml | Out-File "$Output/manual_diagram.puml" -Encoding UTF8
    Write-Host "✅ Diagramma manuale generato: $Output/manual_diagram.puml" -ForegroundColor Green
}

# MAIN EXECUTION
New-Item -Path $OutputDir -ItemType Directory -Force | Out-Null

Write-Host "Progetto: $ProjectPath" -ForegroundColor Cyan
Write-Host "Output: $OutputDir" -ForegroundColor Cyan

# Prova vari metodi
$success = $false

Write-Host "`n--- Metodo 1: class_diagram ---" -ForegroundColor Yellow
$success = Generate-WithClassDiagram -Path $ProjectPath -Output $OutputDir

if (-not $success) {
    Write-Host "`n--- Metodo 2: dcdg ---" -ForegroundColor Yellow
    $success = Generate-WithDCDG -Path $ProjectPath -Output $OutputDir
}

if (-not $success) {
    Write-Host "`n--- Metodo 3: Analisi manuale ---" -ForegroundColor Yellow
    Generate-ManualAnalysis -Path $ProjectPath -Output $OutputDir
}

# Genera anche XMI per Enterprise Architect
Write-Host "`n--- Generazione XMI per EA ---" -ForegroundColor Cyan

$xmi = @"
<?xml version="1.0" encoding="UTF-8"?>
<XMI xmi:version="2.1" xmlns:uml="http://www.omg.org/spec/UML/20131001">
  <uml:Model xmi:id="EAID_MODEL_1" name="DartProject">
    <packagedElement xmi:type="uml:Package" xmi:id="EAID_PKG_1" name="DartClasses">
"@

# Leggi il file PUML generato e converti in XMI
if (Test-Path "$OutputDir/diagram.puml") {
    $pumlContent = Get-Content "$OutputDir/diagram.puml" -Raw

    # Estrai classi dal PUML (semplificato)
    $classMatches = [regex]::Matches($pumlContent, "class\s+(\w+)")

    foreach ($match in $classMatches) {
        $className = $match.Groups[1].Value
        $classId = "EAID_" + [guid]::NewGuid().ToString("N").Substring(0, 8).ToUpper()

        $xmi += @"
      <packagedElement xmi:type="uml:Class" xmi:id="$classId" name="$className">
        <ownedComment xmi:type="uml:Comment" xmi:id="EAID_CMT_$classId" body="DartClass"/>
      </packagedElement>
"@
    }
}

$xmi += @"
    </packagedElement>
  </uml:Model>
</XMI>
"@

$xmi | Out-File "$OutputDir/dart_project.xmi" -Encoding UTF8
Write-Host "✅ XMI generato: $OutputDir/dart_project.xmi" -ForegroundColor Green

# Report finale
Write-Host "`n=== REPORT FINALE ===" -ForegroundColor Green
Get-ChildItem $OutputDir | ForEach-Object {
    Write-Host "  ✅ $($_.Name) ($([math]::Round($_.Length/1KB, 2)) KB)" -ForegroundColor Cyan
}

Write-Host "`nPer importare in Enterprise Architect:" -ForegroundColor Yellow
Write-Host "1. Apri EA" -ForegroundColor White
Write-Host "2. Project → Import/Export → Import XML" -ForegroundColor White
Write-Host "3. Seleziona: $OutputDir\dart_project.xmi" -ForegroundColor White
Write-Host "4. Usa formato: XMI 2.1" -ForegroundColor White