# Script: Ask-DeepSeekForUML.ps1
$projectPath = "C:\tuo\progetto\livescore"

# Raccolgi tutti i file Dart principali
$mainFiles = @(
    "lib/main.dart",
    "lib/app.dart",
    "lib/screens/",
    "lib/models/",
    "lib/services/"
) | ForEach-Object {
    if (Test-Path (Join-Path $projectPath $_)) {
        if ((Get-Item (Join-Path $projectPath $_)) -is [System.IO.DirectoryInfo]) {
            Get-ChildItem (Join-Path $projectPath $_) -Filter "*.dart" | Select-Object -First 3
        } else {
            Get-Item (Join-Path $projectPath $_)
        }
    }
}

# Crea prompt per DeepSeek
$prompt = "Crea un diagramma UML PlantUML per questa app Flutter livescore.`n`n"

foreach ($file in $mainFiles) {
    if ($file -ne $null) {
        $content = Get-Content $file.FullName -Raw
        $prompt += "File: $($file.Name)`n"
        $prompt += "```dart`n"
        $prompt += $content.Substring(0, [Math]::Min(500, $content.Length))
        $prompt += "`n````n`n"
    }
}

$prompt += "Genera solo il codice PlantUML senza spiegazioni."

# Salva prompt per copiare in DeepSeek
$prompt | Out-File "deepseek_uml_prompt.txt" -Encoding UTF8

Write-Host "✅ Prompt creato: deepseek_uml_prompt.txt" -ForegroundColor Green
Write-Host "Copia il contenuto in chat.deepseek.com" -ForegroundColor Yellow
Write-Host "Chiedi: 'Genera PlantUML per questa struttura'" -ForegroundColor Yellow