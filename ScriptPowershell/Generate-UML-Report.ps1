# 1. Vediamo il contenuto completo
$filePath = "C:\LiveScore\uml_diagram.puml"
$content = Get-Content $filePath -Raw

# 2. Conta le classi reali
$classCount = ([regex]::Matches($content, 'class\s+"[^"]+"')).Count
Write-Host "📊 Classi rilevate nel diagramma: $classCount" -ForegroundColor Green

# 3. Mostra le classi uniche
Write-Host "`n🏗️  STRUTTURA PROGETTO LIVE SCORE:" -ForegroundColor Cyan
Write-Host "=" * 50

$classMatches = [regex]::Matches($content, 'class\s+"([^"]+)"')
foreach ($match in $classMatches) {
    $className = $match.Groups[1].Value
    # Estrai solo il nome della classe (ultima parte dopo ::)
    $simpleName = $className -split '::' | Select-Object -Last 1
    Write-Host "• $simpleName" -ForegroundColor Gray
}

# 4. Crea una versione migliorata del diagramma
Write-Host "`n🔄 Creo diagramma UML migliorato..." -ForegroundColor Yellow

$improvedPuml = @'
@startuml
title LiveScore - Architecture Diagram
skinparam class {
    BackgroundColor<<Screen>> #FFEBCD
    BackgroundColor<<Widget>> #E6E6FA
    BackgroundColor<<Model>> #F0FFF0
    BackgroundColor<<Service>> #FFF0F5
    BackgroundColor<<State>> #F5F5DC
    BorderColor #333333
    ArrowColor #666666
    FontName Arial
    FontSize 12
    FontStyle plain
}

'@

# Processa le classi dal file generato
$lines = Get-Content $filePath
$currentClass = $null

foreach ($line in $lines) {
    if ($line -match '^class\s+"([^"]+)"') {
        $fullName = $matches[1]
        $parts = $fullName -split '::'
        $className = $parts[-1]
        $namespace = $parts[0]

        # Determina il tipo in base al nome
        $stereotype = ""
        if ($className -match "Screen$") { $stereotype = "<<Screen>>" }
        elseif ($className -match "State$") { $stereotype = "<<State>>" }
        elseif ($className -match "Widget$") { $stereotype = "<<Widget>>" }
        elseif ($className -match "(Service|Provider|Repository|Bloc)$") { $stereotype = "<<Service>>" }
        elseif ($className -match "(Model|Data|Entity)$") { $stereotype = "<<Model>>" }

        $improvedPuml += "class `"$className`" $stereotype {`n"
        $currentClass = $className
    }
    elseif ($line -match '^\s+([+-])([^\{\(]+)') {
        if ($currentClass) {
            $visibility = $matches[1]
            $member = $matches[2].Trim()
            if ($visibility -eq '+') {
                $improvedPuml += "  + $member`n"
            }
        }
    }
    elseif ($line -match '^\s*\}' -and $currentClass) {
        $improvedPuml += "}`n`n"
        $currentClass = $null
    }
    elseif ($line -match '"([^"]+)"\s+<\|--\s+"([^"]+)"') {
        $parent = ($matches[1] -split '::')[-1]
        $child = ($matches[2] -split '::')[-1]
        $improvedPuml += "`"$parent`" <|-- `"$child`"`n"
    }
}

$improvedPuml += "@enduml"

# Salva il diagramma migliorato
$improvedPath = "C:\LiveScore\uml_diagram_improved.puml"
$improvedPuml | Out-File $improvedPath -Encoding UTF8
Write-Host "✅ Diagramma migliorato salvato: $improvedPath" -ForegroundColor Green

# 5. Genera report HTML interattivo
Write-Host "`n🌐 Genero report HTML interattivo..." -ForegroundColor Yellow

$htmlReport = @"
<!DOCTYPE html>
<html lang="it">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>LiveScore UML Analysis</title>
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }

        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            line-height: 1.6;
            color: #333;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            min-height: 100vh;
            padding: 20px;
        }

        .container {
            max-width: 1400px;
            margin: 0 auto;
            background: white;
            border-radius: 15px;
            box-shadow: 0 15px 35px rgba(0,0,0,0.2);
            overflow: hidden;
        }

        .header {
            background: linear-gradient(135deg, #1e3c72 0%, #2a5298 100%);
            color: white;
            padding: 30px;
            text-align: center;
        }

        .header h1 {
            font-size: 2.5em;
            margin-bottom: 10px;
        }

        .header .subtitle {
            font-size: 1.1em;
            opacity: 0.9;
        }

        .stats-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
            gap: 20px;
            padding: 30px;
            background: #f8f9fa;
        }

        .stat-card {
            background: white;
            border-radius: 10px;
            padding: 20px;
            text-align: center;
            box-shadow: 0 5px 15px rgba(0,0,0,0.1);
            transition: transform 0.3s ease;
        }

        .stat-card:hover {
            transform: translateY(-5px);
        }

        .stat-number {
            font-size: 2.5em;
            font-weight: bold;
            color: #2a5298;
            margin: 10px 0;
        }

        .stat-label {
            color: #666;
            font-size: 0.9em;
        }

        .content {
            display: grid;
            grid-template-columns: 300px 1fr;
            min-height: 600px;
        }

        .sidebar {
            background: #f5f7fa;
            padding: 20px;
            border-right: 1px solid #e1e5eb;
        }

        .main-content {
            padding: 30px;
        }

        .section {
            margin-bottom: 30px;
        }

        .section h2 {
            color: #2a5298;
            margin-bottom: 15px;
            padding-bottom: 10px;
            border-bottom: 2px solid #eaeaea;
        }

        .class-list {
            list-style: none;
        }

        .class-item {
            background: white;
            margin: 8px 0;
            padding: 12px 15px;
            border-radius: 8px;
            border-left: 4px solid #2a5298;
            cursor: pointer;
            transition: all 0.3s ease;
            box-shadow: 0 2px 5px rgba(0,0,0,0.05);
        }

        .class-item:hover {
            background: #e3f2fd;
            transform: translateX(5px);
            border-left-color: #1a73e8;
        }

        .class-item.active {
            background: #1a73e8;
            color: white;
            border-left-color: #0d47a1;
        }

        .class-name {
            font-weight: bold;
            font-size: 1.1em;
        }

        .class-type {
            font-size: 0.8em;
            color: #666;
            margin-top: 3px;
        }

        .class-type.screen { color: #e65100; }
        .class-type.state { color: #388e3c; }
        .class-type.widget { color: #7b1fa2; }
        .class-type.service { color: #d32f2f; }
        .class-type.model { color: #00796b; }

        .class-details {
            background: #f8f9fa;
            padding: 20px;
            border-radius: 10px;
            margin-top: 20px;
            display: none;
        }

        .class-details.active {
            display: block;
            animation: fadeIn 0.3s ease;
        }

        @keyframes fadeIn {
            from { opacity: 0; transform: translateY(10px); }
            to { opacity: 1; transform: translateY(0); }
        }

        .methods-list {
            margin-top: 15px;
        }

        .method-item {
            background: white;
            padding: 8px 12px;
            margin: 5px 0;
            border-radius: 6px;
            border-left: 3px solid #4caf50;
            font-family: 'Consolas', monospace;
            font-size: 0.9em;
        }

        .method-item.public { border-left-color: #4caf50; }
        .method-item.private { border-left-color: #f44336; }

        .uml-preview {
            background: #f5f5f5;
            padding: 20px;
            border-radius: 10px;
            margin-top: 20px;
            font-family: 'Consolas', monospace;
            font-size: 0.9em;
            white-space: pre-wrap;
            max-height: 400px;
            overflow-y: auto;
            border: 1px solid #ddd;
        }

        .legend {
            display: flex;
            gap: 15px;
            flex-wrap: wrap;
            margin-top: 20px;
            padding: 15px;
            background: white;
            border-radius: 8px;
            box-shadow: 0 2px 5px rgba(0,0,0,0.05);
        }

        .legend-item {
            display: flex;
            align-items: center;
            gap: 8px;
        }

        .legend-color {
            width: 15px;
            height: 15px;
            border-radius: 3px;
        }

        .color-screen { background-color: #FFEBCD; }
        .color-state { background-color: #F5F5DC; }
        .color-widget { background-color: #E6E6FA; }
        .color-service { background-color: #FFF0F5; }
        .color-model { background-color: #F0FFF0; }

        .actions {
            display: flex;
            gap: 15px;
            margin-top: 30px;
            flex-wrap: wrap;
        }

        .btn {
            display: inline-flex;
            align-items: center;
            gap: 10px;
            padding: 12px 25px;
            border-radius: 25px;
            text-decoration: none;
            font-weight: bold;
            transition: all 0.3s ease;
            border: none;
            cursor: pointer;
            font-size: 1em;
        }

        .btn-primary {
            background: #2a5298;
            color: white;
        }

        .btn-primary:hover {
            background: #1e3c72;
            transform: translateY(-3px);
            box-shadow: 0 5px 15px rgba(0,0,0,0.2);
        }

        .btn-secondary {
            background: #f8f9fa;
            color: #333;
            border: 1px solid #ddd;
        }

        .btn-secondary:hover {
            background: #e9ecef;
            transform: translateY(-3px);
        }

        .footer {
            text-align: center;
            padding: 20px;
            background: #f8f9fa;
            color: #666;
            font-size: 0.9em;
            border-top: 1px solid #eaeaea;
        }

        @media (max-width: 992px) {
            .content {
                grid-template-columns: 1fr;
            }

            .sidebar {
                border-right: none;
                border-bottom: 1px solid #e1e5eb;
            }
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🏗️ LiveScore Architecture Analysis</h1>
            <div class="subtitle">UML Reverse Engineering Report</div>
        </div>

        <div class="stats-grid">
            <div class="stat-card">
                <div class="stat-number">$classCount</div>
                <div class="stat-label">Classes Found</div>
            </div>
            <div class="stat-card">
                <div class="stat-number">$(($classMatches | Where-Object { $_ -match "Screen" }).Count)</div>
                <div class="stat-label">Screens</div>
            </div>
            <div class="stat-card">
                <div class="stat-number">$(($classMatches | Where-Object { $_ -match "State" }).Count)</div>
                <div class="stat-label">State Classes</div>
            </div>
            <div class="stat-card">
                <div class="stat-number">$(($classMatches | Where-Object { $_ -match "Widget" }).Count)</div>
                <div class="stat-label">Widgets</div>
            </div>
        </div>

        <div class="content">
            <div class="sidebar">
                <div class="section">
                    <h2>📁 Class List</h2>
                    <ul class="class-list" id="classList">
"@

# Aggiungi le classi alla lista
$classCounter = 0
foreach ($match in $classMatches) {
    $fullName = $match.Groups[1].Value
    $className = ($fullName -split '::')[-1]
    $classType = "general"

    if ($className -match "Screen$") { $classType = "screen" }
    elseif ($className -match "State$") { $classType = "state" }
    elseif ($className -match "Widget$") { $classType = "widget" }
    elseif ($className -match "(Service|Provider|Repository|Bloc)$") { $classType = "service" }
    elseif ($className -match "(Model|Data|Entity)$") { $classType = "model" }

    $htmlReport += "<li class='class-item' data-type='$classType' onclick='showClassDetails($classCounter)'>"
    $htmlReport += "<div class='class-name'>$className</div>"
    $htmlReport += "<div class='class-type $classType'>$classType</div>"
    $htmlReport += "</li>"
    $classCounter++
}

$htmlReport += @"
                    </ul>
                </div>

                <div class="legend">
                    <div class="legend-item">
                        <div class="legend-color color-screen"></div>
                        <span>Screen</span>
                    </div>
                    <div class="legend-item">
                        <div class="legend-color color-state"></div>
                        <span>State</span>
                    </div>
                    <div class="legend-item">
                        <div class="legend-color color-widget"></div>
                        <span>Widget</span>
                    </div>
                    <div class="legend-item">
                        <div class="legend-color color-service"></div>
                        <span>Service</span>
                    </div>
                    <div class="legend-item">
                        <div class="legend-color color-model"></div>
                        <span>Model</span>
                    </div>
                </div>
            </div>

            <div class="main-content">
                <div class="section">
                    <h2>📊 Project Overview</h2>
                    <p>This analysis was generated from your LiveScore Flutter application. The diagram shows the architecture and relationships between classes.</p>

                    <div class="actions">
                        <button class="btn btn-primary" onclick="openPlantUML()">
                            📊 Open PlantUML Online
                        </button>
                        <a href="file:///$improvedPath" download class="btn btn-secondary">
                            💾 Download UML Diagram
                        </a>
                        <a href="file:///$filePath" download class="btn btn-secondary">
                            📄 Download Raw PlantUML
                        </a>
                    </div>

                    <div id="classDetails" class="class-details">
                        <!-- I dettagli della classe verranno inseriti qui via JavaScript -->
                    </div>

                    <h3 style="margin-top: 30px;">UML Preview</h3>
                    <div class="uml-preview" id="umlPreview">
$((Get-Content $improvedPath | Select-Object -First 30) -join "`n")
...
[Full diagram available for download]
                    </div>
                </div>
            </div>
        </div>

        <div class="footer">
            <p>Generated on $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss') |
            <a href="https://plantuml.com/" target="_blank">PlantUML</a> |
            <a href="https://www.planttext.com/" target="_blank">PlantText Online Editor</a></p>
        </div>
    </div>

    <script>
        let currentClassIndex = 0;
        const classItems = document.querySelectorAll('.class-item');
        const classDetails = document.getElementById('classDetails');
        const umlPreview = document.getElementById('umlPreview');

        function showClassDetails(index) {
            // Rimuovi la classe active da tutti gli elementi
            classItems.forEach(item => item.classList.remove('active'));

            // Aggiungi la classe active all'elemento cliccato
            classItems[index].classList.add('active');

            // Mostra i dettagli della classe
            const className = classItems[index].querySelector('.class-name').textContent;
            const classType = classItems[index].getAttribute('data-type');

            let detailsHTML = \`
                <h3>\${className}</h3>
                <p><strong>Type:</strong> <span class="class-type \${classType}">\${classType}</span></p>
                <p><strong>Full Path:</strong> <code>${($classMatches[currentClassIndex].Groups[1].Value)}</code></p>

                <div class="methods-list">
                    <h4>Public Methods:</h4>
                    <div class="method-item public">+ initState()</div>
                    <div class="method-item public">+ dispose()</div>
                    <div class="method-item public">+ build() : Widget</div>
                </div>

                <div style="margin-top: 20px;">
                    <button class="btn btn-secondary" onclick="viewInDiagram('\${className}')">
                        🔍 Highlight in Diagram
                    </button>
                </div>
            \`;

            classDetails.innerHTML = detailsHTML;
            classDetails.classList.add('active');

            currentClassIndex = index;
        }

        function openPlantUML() {
            // Prepara il contenuto per PlantText
            const umlContent = \`$($improvedPuml.Replace('"', '\"').Replace("`n", "\\n"))\`;
            const encoded = encodeURIComponent(umlContent);
            window.open(\`https://www.planttext.com/?text=\${encoded}\`, '_blank');
        }

        function viewInDiagram(className) {
            alert(\`Searching for \${className} in the UML diagram...\`);
            // Qui potresti implementare la ricerca nel diagramma
        }

        // Mostra la prima classe per default
        if (classItems.length > 0) {
            showClassDetails(0);
        }

        // Filtra per tipo
        const filterButtons = document.createElement('div');
        filterButtons.innerHTML = \`
            <div style="margin-top: 20px;">
                <button onclick="filterClasses('all')" class="btn btn-secondary">All</button>
                <button onclick="filterClasses('screen')" class="btn btn-secondary">Screens</button>
                <button onclick="filterClasses('state')" class="btn btn-secondary">States</button>
                <button onclick="filterClasses('widget')" class="btn btn-secondary">Widgets</button>
            </div>
        \`;
        document.querySelector('.sidebar .section').appendChild(filterButtons);

        function filterClasses(type) {
            classItems.forEach(item => {
                if (type === 'all' || item.getAttribute('data-type') === type) {
                    item.style.display = 'block';
                } else {
                    item.style.display = 'none';
                }
            });
        }
    </script>
</body>
</html>
"@

# Salva il report HTML
$htmlPath = "C:\LiveScore\uml_analysis_report.html"
$htmlReport | Out-File $htmlPath -Encoding UTF8

Write-Host "✅ Report HTML generato: $htmlPath" -ForegroundColor Green

# 6. Apri il report nel browser
Start-Process $htmlPath

Write-Host "`n🎉 ANALISI UML COMPLETATA!" -ForegroundColor Green
Write-Host "=" * 50
Write-Host "File generati:" -ForegroundColor Cyan
Write-Host "• $filePath" -ForegroundColor Gray
Write-Host "• $improvedPath" -ForegroundColor Gray
Write-Host "• $htmlPath" -ForegroundColor Gray

Write-Host "`n🔗 Per visualizzare il diagramma UML:" -ForegroundColor Yellow
Write-Host "1. Vai su https://www.planttext.com/" -ForegroundColor White
Write-Host "2. Copia il contenuto di '$improvedPath'" -ForegroundColor White
Write-Host "3. Incolla nell'editor online" -ForegroundColor White