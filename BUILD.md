# Compilar Forja v0.9.8 Beta

En Windows x64 instalá Godot Standard 4.7.2 estable, sus plantillas de exportación de la misma versión y Go 1.24 o posterior (el binario MCP de esta distribución fue compilado con Go 1.27.5). Agregá godot y go al PATH. En PowerShell, desde la raíz del repositorio, ejecutá

```powershell
New-Item -ItemType Directory -Force -Path dist | Out-Null
godot --headless --path editor --import
godot --headless --path editor -s ../tests/sync_author.gd
godot --headless --path editor --export-release "Windows Desktop" ../dist/Forja.exe
Push-Location mcp
go build -buildvcs=false -trimpath -ldflags="-s -w" -o ../dist/ForjaMCP.exe .
Pop-Location
Copy-Item Temas,Idiomas,licenses,examples,LICENSE,README.md,CHANGELOG.md,REPORTING.md,art/Forja.ico -Destination dist -Recurse -Force
.\dist\Forja.exe
```

El preset integra los datos y el icono en un ejecutable gráfico. Go solo usa la biblioteca estándar. El cliente MCP invoca el segundo ejecutable con esta línea y se comunica por entrada y salida estándar.

```powershell
.\dist\ForjaMCP.exe --mcp "$env:APPDATA\ForjaPublicBeta\puente"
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
