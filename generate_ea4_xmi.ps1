# Salva come: C:\livescore\generate_ea4_xmi.ps1
# COPIA TUTTO

Write-Host "=== XMI PER ENTERPRISE ARCHITECT 4.0 ===" -ForegroundColor Cyan

$projectPath = "C:\livescore"
$outputDir = "C:\livescore_uml_output"

# Analizza classi Dart (versione semplificata)
Write-Host "Analisi progetto..." -ForegroundColor Yellow

$classes = @()
$libPath = "$projectPath\lib"

if (Test-Path $libPath) {
    $dartFiles = Get-ChildItem -Path $libPath -Recurse -Filter "*.dart" -File
    
    foreach ($file in $dartFiles) {
        $content = Get-Content $file.FullName -Raw -ErrorAction SilentlyContinue
        
        # Pattern semplice per trovare classi
        if ($content -match "^\s*class\s+(\w+)") {
            $classes += @{
                Name = $matches[1]
                File = $file.Name
            }
        }
    }
}

Write-Host "Trovate $($classes.Count) classi" -ForegroundColor Green

# XMI 1.0 - MASSIMA COMPATIBILITÀ CON EA 4.0
$xmi = '<?xml version="1.0" encoding="UTF-8"?>'
$xmi += @"
<XMI xmi.version="1.0">
  <XMI.header>
    <XMI.documentation>
      <XMI.exporter>EA 4.0 Dart Importer</XMI.exporter>
    </XMI.documentation>
    <XMI.metamodel xmi.name="UML" xmi.version="1.3"/>
  </XMI.header>
  <XMI.content>
    <UML:Model name="Livescore">
"@

# Aggiungi classi (formato EA 4.0)
foreach ($class in $classes) {
    $xmi += @"
      <UML:Class name="$($class.Name)">
        <UML:ModelElement.stereotype>
          <UML:Stereotype name="DartClass"/>
        </UML:ModelElement.stereotype>
      </UML:Class>
"@
}

$xmi += @"
    </UML:Model>
  </XMI.content>
</XMI>
"@

# Salva
$xmiPath = "$outputDir\ea4_livescore.xml"
$xmi | Out-File $xmiPath -Encoding UTF8

Write-Host "✅ File XMI per EA 4.0: $xmiPath" -ForegroundColor Green

# Crea anche formato XML semplice (alternativa)
$simpleXml = @"
<?xml version="1.0"?>
<Model name="Livescore">
  <Classes>
$(foreach ($class in $classes) {
    "    <Class name=`"$($class.Name)`"/>"})
  </Classes>
</Model>
"@

$simpleXml | Out-File "$outputDir\simple_model.xml" -Encoding UTF8

# Istruzioni specifiche EA 4.0
$instructions = @"
ISTRUZIONI IMPORT PER ENTERPRISE ARCHITECT 4.0
===============================================
EA VERSIONE: 4.0 (2004-2005)
FORMATO SUPPORTATO: XMI 1.0 / XML semplice

FILE GENERATI:
1. $outputDir\ea4_livescore.xml (XMI 1.0)
2. $outputDir\simple_model.xml (XML semplice)

PASSAGGI IN EA 4.0:
-------------------
METODO A: IMPORT XMI (Raccomandato)
1. Project → Import/Export → Import XML
2. Seleziona: ea4_livescore.xml
3. Formato: XMI 1.0 (o XMI 1.1)
4. Opzioni:
   - Import as New Package
   - Package Name: Livescore
   - Strip GUIDs: NO
5. Clicca Import

METODO B: IMPORT XML SEMPLICE
1. Project → Import/Export → Import XML
2. Seleziona: simple_model.xml
3. Formato: XML
4. Seguire wizard

METODO C: CREAZIONE MANUALE (se import fallisce)
1. In EA 4.0: Project Browser → Add Package
2. Nome: Livescore
3. Per ogni classe: Add → Class
4. Nome: [nome classe]

LIMITAZIONI EA 4.0:
- Supporta XMI 1.0/1.1, NON 1.2/2.0
- Namespace possono causare errori
- Formati moderni non compatibili

TROUBLESHOOTING:
1. Se errore namespace: rimuovere righe xmlns
2. Se vuoto: usare simple_model.xml
3. Se EA crasha: ridurre numero classi (max 50)
===============================================
"@

$instructions | Out-File "$outputDir\ea4_instructions.txt" -Encoding UTF8

Write-Host "`n📋 Istruzioni salvate: $outputDir\ea4_instructions.txt" -ForegroundColor Cyan