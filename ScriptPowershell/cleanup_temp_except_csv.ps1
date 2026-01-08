# cleanup_temp_except_csv.ps1
# Versione corretta - PowerShell

$ErrorActionPreference = "Continue"
$tempPath = "$env:LOCALAPPDATA\Temp"

Write-Host "=== PULIZIA CARTELLA TEMP (MANTIENI CSV) ===" -ForegroundColor Cyan
Write-Host "Percorso: $tempPath"
Write-Host ""

# Analisi iniziale
Write-Host "Analisi in corso..." -ForegroundColor Gray
try {
    $allItems = Get-ChildItem -Path $tempPath -Recurse -Force -ErrorAction SilentlyContinue
} catch {
    Write-Host "Errore nell'accesso alla cartella Temp." -ForegroundColor Red
    exit 1
}

$files = $allItems | Where-Object { $_.PSIsContainer -eq $false }
$folders = $allItems | Where-Object { $_.PSIsContainer -eq $true }

$totalFiles = $files.Count
$totalFolders = $folders.Count

# Calcola dimensione totale
$totalSizeBytes = 0
foreach ($file in $files) {
    $totalSizeBytes += $file.Length
}
$totalSizeMB = [math]::Round($totalSizeBytes / 1MB, 2)

Write-Host "STATISTICHE INIZIALI:" -ForegroundColor White
Write-Host "  - File totali: $totalFiles"
Write-Host "  - Cartelle totali: $totalFolders"
Write-Host "  - Dimensione totale: $totalSizeMB MB"
Write-Host ""

# Chiedi conferma
Write-Host "ATTENZIONE:" -ForegroundColor Yellow
Write-Host "  Verranno ELIMINATI tutti i file tranne:"
Write-Host "  • File .csv (tutti preservati)"
Write-Host "  • File .txt (tutti preservati)"
Write-Host "  • File di sistema (desktop.ini, thumbs.db)"
Write-Host ""

$confirmation = Read-Host "Procedere? (S/N)"
if ($confirmation -notmatch "^[Ss](i|I)?$") {
    Write-Host "Operazione annullata." -ForegroundColor Red
    exit 0
}

Write-Host ""
Write-Host "Inizio pulizia..." -ForegroundColor Green

# ELIMINAZIONE FILE
$deletedFiles = 0
$deletedSize = 0
$keptFiles = 0
$errors = 0

foreach ($file in $files) {
    $fileName = $file.Name
    $fullPath = $file.FullName
    $size = $file.Length
    $extension = $file.Extension.ToLower()

    # Controlla se mantenere il file
    if ($extension -eq ".csv" -or $extension -eq ".txt") {
        $keptFiles++
        # Log solo i primi 5
        if ($keptFiles -le 5) {
            $sizeKB = [math]::Round($size / 1KB, 1)
            Write-Host "  [KEEP] $fileName ($sizeKB KB)" -ForegroundColor DarkGreen
        }
        continue
    }

    # Mantieni file di sistema
    if ($fileName -eq "desktop.ini" -or $fileName -eq "thumbs.db" -or $fileName -eq "ehthumbs.db") {
        continue
    }

    # Elimina gli altri file
    try {
        Remove-Item -Path $fullPath -Force -ErrorAction Stop
        $deletedFiles++
        $deletedSize += $size

        # Log solo i primi 10
        if ($deletedFiles -le 10) {
            Write-Host "  [DEL] $fileName" -ForegroundColor DarkGray
        }
    } catch {
        $errors++
        Write-Host "  [ERR] $fileName - $($_.Exception.Message)" -ForegroundColor DarkYellow
    }
}

# ELIMINAZIONE CARTELLE VUOTE
$deletedFolders = 0
foreach ($folder in $folders | Sort-Object FullName -Descending) {
    try {
        $items = Get-ChildItem -Path $folder.FullName -Force -ErrorAction SilentlyContinue
        if ($items.Count -eq 0) {
            Remove-Item -Path $folder.FullName -Force -Recurse
            $deletedFolders++
        }
    } catch {
        # Ignora errori
    }
}

# REPORT FINALE
Write-Host ""
Write-Host "=" * 50
Write-Host "REPORT FINALE:" -ForegroundColor Cyan
Write-Host "=" * 50
Write-Host "File eliminati: $deletedFiles" -ForegroundColor Green
$deletedMB = [math]::Round($deletedSize / 1MB, 2)
Write-Host "Spazio liberato: $deletedMB MB" -ForegroundColor Green
Write-Host "Cartelle eliminate: $deletedFolders" -ForegroundColor Gray
Write-Host "File mantenuti (CSV/TXT): $keptFiles" -ForegroundColor Blue
Write-Host "Errori: $errors" -ForegroundColor $(if ($errors -gt 0) { "Yellow" } else { "Gray" })
Write-Host ""

# MOSTRA CSV RIMASTI
$csvFiles = Get-ChildItem -Path $tempPath -Filter "*.csv" -Recurse -Force -ErrorAction SilentlyContinue
$txtFiles = Get-ChildItem -Path $tempPath -Filter "*.txt" -Recurse -Force -ErrorAction SilentlyContinue

Write-Host "File CSV rimasti: $($csvFiles.Count)" -ForegroundColor Blue
if ($csvFiles.Count -gt 0) {
    $csvFiles | Select-Object -First 5 | ForEach-Object {
        $sizeMB = [math]::Round($_.Length / 1MB, 2)
        $ageDays = [math]::Round(((Get-Date) - $_.LastWriteTime).TotalDays)
        Write-Host "  - $($_.Name) ($sizeMB MB, $ageDays giorni fa)" -ForegroundColor Gray
    }
    if ($csvFiles.Count -gt 5) {
        Write-Host "  ... e altri $($csvFiles.Count - 5) file CSV" -ForegroundColor Gray
    }
}

Write-Host ""
Write-Host "Pulizia completata!" -ForegroundColor Green

# Chiedi se aprire la cartella
$open = Read-Host "Aprire la cartella Temp? (S/N)"
if ($open -match "^[Ss]") {
    explorer $tempPath
}