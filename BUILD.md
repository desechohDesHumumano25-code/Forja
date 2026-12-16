# Compilar Forja 0.9.8-beta.2-lab31 (candidato privado)

El ZIP Windows x64 de esta candidata se exportó desde Linux con Godot Standard 4.7.2 oficial y sus plantillas correspondientes. Para reproducir el entorno del ejecutable usá Godot Standard 4.7.2 con las plantillas de la misma versión. Las 18 suites y las 44 comprobaciones focalizadas del informe Linux adjunto se corrieron aparte con Godot 4.8; no atribuir esa batería completa a 4.7.2.

## Compilar el editor

Agregá godot al PATH. En PowerShell, desde la raíz del repositorio, ejecutá:

```powershell
New-Item -ItemType Directory -Force -Path dist | Out-Null
godot --headless --path editor --import
godot --headless --path editor -s ../tests/sync_author.gd
godot --headless --path editor --export-release "Windows Desktop" ../dist/ForjaLab31Candidate.exe
Copy-Item Temas,Idiomas,licenses,examples,LICENSE,README.md,CHANGELOG.md,REPORTING.md,art/Forja.ico -Destination dist -Recurse -Force
.\dist\ForjaLab31Candidate.exe
```

El preset integra los datos y el icono en un ejecutable gráfico. El editor funciona sin el puente MCP; el paquete Windows probado no lo incluye.

## Compilar el puente MCP opcional por separado

Si estás desarrollando el puente, instalá Go 1.24 o posterior y agregá go al PATH. Go solo usa la biblioteca estándar. Desde la raíz en PowerShell:

```powershell
Push-Location mcp
go build -buildvcs=false -trimpath -ldflags="-s -w" -o ../dist/ForjaLab31MCP.exe .
Pop-Location
```

El cliente MCP invoca el ejecutable del puente con esta línea y se comunica por entrada y salida estándar.

```powershell
.\dist\ForjaLab31MCP.exe --mcp "$env:APPDATA\ForjaLab31Candidate\puente"
```

## Prueba automatizada opcional en Linux

Con el proyecto importado, desde la raíz y usando Bash

```bash
XDG_DATA_HOME=$(mktemp -d) FORJA_TEST=1 timeout 20 godot --headless --path editor -s "$PWD/tests/smoke.gd"
```

Para probar los espacios de trabajo, repetí el comando con `tests/workspaces.gd` en lugar de `tests/smoke.gd`.

Buscá PASS y comprobá que no aparezcan errores de script. El directorio temporal aísla el autoguardado.

Para ajustar la firma pública, cambiá solo la constante `AUTHOR` de `editor/main.gd`. El paso `sync_author.gd` sincroniza los créditos del README antes de empaquetar.

Distribuí Idiomas/ junto al ejecutable. En desarrollo se usa ../Idiomas desde editor/. Para probar ejecutá FORJA_TEST=1 godot --headless --path editor -s "$PWD/tests/languages.gd" con un perfil temporal.
