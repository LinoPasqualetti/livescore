# ============================================
# UML RESULTS VIEWER
# ============================================

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  LIVE SCORE UML RESULTS VIEWER" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# Trova l'ultima analisi
$reports = Get-ChildItem "C:\LiveScore\uml_*" -Directory | Sort-Object CreationTime -Descending

if ($reports.Count -eq 0) {
    Write-Host "❌ Nessuna analisi trovata!" -ForegroundColor Red
    exit 1
}

$latest = $reports[0]
Write-Host "Ultima analisi: $($latest.Name)" -ForegroundColor Green
Write-Host "Data: $($latest.CreationTime)" -ForegroundColor Gray

# Mostra file generati
Write-Host "`n📁 FILE GENERATI:" -ForegroundColor Yellow
Get-ChildItem $latest.FullName | ForEach-Object {
    $size = "{0:N1} KB" -f ($_.Length / 1KB)
    Write-Host "  • $($_.Name) ($size)" -ForegroundColor Gray
}

# Menu interattivo
Write-Host "`n🔧 AZIONI:" -ForegroundColor Cyan
Write-Host "1. 📊 Apri report HTML" -ForegroundColor White
Write-Host "2. 📋 Mostra diagramma UML" -ForegroundColor White
Write-Host "3. 🌐 Apri PlantText online" -ForegroundColor White
Write-Host "4. 📁 Apri cartella risultati" -ForegroundColor White
Write-Host "5. 🔍 Analizza struttura" -ForegroundColor White
Write-Host "6. 🚪 Esci" -ForegroundColor White

$choice = Read-Host "`nSeleziona opzione (1-6)"

switch ($choice) {
    '1' {
        # Apri report HTML
        $reportFile = "$latest\report.html"
        if (Test-Path $reportFile) {
            Start-Process $reportFile
            Write-Host "✅ Report aperto nel browser" -ForegroundColor Green
        } else {
            Write-Host "❌ File report non trovato" -ForegroundColor Red
        }
    }
    '2' {
        # Mostra diagramma UML
        $pumlFile = "$latest\architecture.puml"
        if (Test-Path $pumlFile) {
            Write-Host "`n📋 DIAGRAMMA UML (prime 40 righe):" -ForegroundColor Yellow
            Get-Content $pumlFile -First 40
            Write-Host "`n... (file completo: $pumlFile)" -ForegroundColor Gray
        } else {
            Write-Host "❌ File UML non trovato" -ForegroundColor Red
        }
    }
    '3' {
        # Apri PlantText online
        $pumlFile = "$latest\architecture.puml"
        if (Test-Path $pumlFile) {
            $content = Get-Content $pumlFile -Raw
            $encoded = [System.Web.HttpUtility]::UrlEncode($content)
            $url = "https://www.planttext.com/?text=$encoded"
            Start-Process $url
            Write-Host "✅ PlantText aperto nel browser" -ForegroundColor Green
            Write-Host "🔗 URL: $url" -ForegroundColor Gray
        }
    }
    '4' {
        # Apri cartella risultati
        Start-Process $latest.FullName
        Write-Host "✅ Cartella aperta: $($latest.FullName)" -ForegroundColor Green
    }
    '5' {
        # Analizza struttura dettagliata
        $pumlFile = "$latest\architecture.puml"
        if (Test-Path $pumlFile) {
            $content = Get-Content $pumlFile -Raw
            
            Write-Host "`n🔍 ANALISI DETTAGLIATA:" -ForegroundColor Yellow
            
            # Trova tutte le classi Screen
            $screenMatches = [regex]::Matches($content, 'class\s+"([^"]+Screen)"')
            Write-Host "📱 SCREEN TROVATE ($($screenMatches.Count)):" -ForegroundColor Cyan
            
            $uniqueScreens = @()
            foreach ($match in $screenMatches) {
                $fullName = $match.Groups[1].Value
                $screenName = ($fullName -split '::')[-1]
                if ($screenName -notin $uniqueScreens) {
                    $uniqueScreens += $screenName
                }
            }
            
            $uniqueScreens | Sort-Object | ForEach-Object {
                Write-Host "  • $_" -ForegroundColor Gray
            }
            
            # Mostra servizi
            $serviceMatches = [regex]::Matches($content, 'class\s+"([^"]+(Service|Helper|Provider))"')
            Write-Host "`n🔧 SERVIZI TROVATI ($($serviceMatches.Count)):" -ForegroundColor Cyan
            
            foreach ($match in $serviceMatches) {
                $fullName = $match.Groups[1].Value
                $serviceName = ($fullName -split '::')[-1]
                Write-Host "  • $serviceName" -ForegroundColor Gray
            }
        }
    }
    '6' {
        Write-Host "Arrivederci!" -ForegroundColor Green
        exit 0
    }
    default {
        Write-Host "❌ Opzione non valida" -ForegroundColor Red
    }
}

Read-Host "`nPremi Enter per continuare"
