# Save as: Analyze-Livescore.ps1
param(
    [string]$LivescorePath = "C:\Users\$env:USERNAME\Documents\livescore",
    [string]$OutputDir = "C:\Livescore_UML"
)

Write-Host "=== ANALISI PROGETTO LIVESCORE ===" -ForegroundColor Cyan

# Verifica che il progetto esista
if (-not (Test-Path $LivescorePath)) {
    Write-Host "❌ Percorso non trovato: $LivescorePath" -ForegroundColor Red
    Write-Host "Cerca il progetto con:" -ForegroundColor Yellow
    Write-Host "Get-ChildItem -Path C:\ -Filter '*livescore*' -Directory -Recurse" -ForegroundColor White
    exit 1
}

# Crea directory output
New-Item -Path $OutputDir -ItemType Directory -Force | Out-Null

# Analizza struttura
$libPath = Join-Path $LivescorePath "lib"
if (-not (Test-Path $libPath)) {
    Write-Host "❌ Cartella 'lib' non trovata nel progetto" -ForegroundColor Red
    exit 1
}

Write-Host "Progetto trovato: $LivescorePath" -ForegroundColor Green
Write-Host "Cartella lib: $libPath" -ForegroundColor Green

# Analizza i file Dart
$dartFiles = Get-ChildItem -Path $libPath -Recurse -Filter "*.dart"
Write-Host "Trovati $($dartFiles.Count) file .dart" -ForegroundColor Cyan

# Salva lista file
$dartFiles | Select-Object Name, Directory |
    Export-Csv "$OutputDir\dart_files.csv" -NoTypeInformation -Encoding UTF8

# Genera analisi JSON
$analysis = @{
    projectName = "Livescore App"
    projectPath = $LivescorePath
    analysisDate = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    totalDartFiles = $dartFiles.Count
    modules = @()
}

# Analizza per directory
$directories = Get-ChildItem $libPath -Directory
foreach ($dir in $directories) {
    $filesInDir = Get-ChildItem $dir.FullName -Recurse -Filter "*.dart"

    $module = @{
        name = $dir.Name
        path = $dir.FullName.Replace($LivescorePath, "")
        fileCount = $filesInDir.Count
        files = @()
    }

    foreach ($file in $filesInDir | Select-Object -First 10) {
        $content = Get-Content $file.FullName -Raw

        # Trova classi principali
        $classMatches = [regex]::Matches($content, "class\s+(\w+)(?:\s+extends\s+(\w+))?")

        $fileInfo = @{
            name = $file.Name
            classes = @()
        }

        foreach ($match in $classMatches) {
            $fileInfo.classes += @{
                className = $match.Groups[1].Value
                extends = if ($match.Groups[2].Success) { $match.Groups[2].Value } else { $null }
            }
        }

        $module.files += $fileInfo
    }

    $analysis.modules += $module
}

# Salva analisi
$analysis | ConvertTo-Json -Depth 10 | Out-File "$OutputDir\analysis.json" -Encoding UTF8
Write-Host "✅ Analisi salvata: $OutputDir\analysis.json" -ForegroundColor Green