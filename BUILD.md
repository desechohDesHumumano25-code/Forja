# Compilar Forja / Build Forja

Esta publicación distribuye el código fuente, no un EXE nuevo. Abrí `editor/project.godot` con Godot Standard 4.7.2. Para compilar, instalá las plantillas de exportación de la misma versión.

This preview ships source code, not a new executable. Open `editor/project.godot` with Godot Standard 4.7.2. Install matching export templates before building.

## Compilar el editor

Agregá godot al PATH. En PowerShell, desde la raíz del repositorio, ejecutá:

```powershell
New-Item -ItemType Directory -Force -Path dist | Out-Null
godot --headless --path editor --import
godot --headless --path editor -s ../tests/sync_author.gd
godot --headless --path editor --export-release "Windows Desktop" ../dist/Forja_Dibujo_QA.exe
Copy-Item Temas,Idiomas,licenses,examples,LICENSE,README.md,CHANGELOG.md,QA,art/Forja.ico -Destination dist -Recurse -Force
.\dist\Forja_Dibujo_QA.exe
```

El preset integra los datos y el icono en un ejecutable gráfico. El editor funciona sin el puente MCP; la receta de exportación anterior no lo incluye: el puente se distribuye aparte bajo el nombre ForjaMCP.exe, que debe colocarse junto al editor compatible.

## Compilar el puente MCP opcional por separado

Si estás desarrollando el puente, instalá Go 1.24 o posterior y agregá go al PATH. Go solo usa la biblioteca estándar. Desde la raíz en PowerShell:

```powershell
Push-Location mcp
go build -buildvcs=false -trimpath -ldflags="-s -w" -o ../dist/ForjaMCP.exe .
Pop-Location
```

El cliente MCP invoca el ejecutable del puente con esta línea y se comunica por entrada y salida estándar.

```powershell
.\dist\ForjaMCP.exe --mcp "$env:APPDATA\ForjaRetoqueQA\puente"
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

## Prueba reproducible del puente (Linux x64)

Colocá Godot Standard 4.7.2 y el binario Linux `ForjaMCP` en la misma carpeta, con permisos de ejecución. Desde este repositorio ejecutá `python3 tests/mcp_e2e.py /ruta/absoluta/agodot-4.7.2` con Python 3. La prueba usa un perfil temporal y un proyecto de ejemplo. Verifica negociación y las siete herramientas vía stdin/stdout, el rechazo sin mutación y deshacer la limpieza. No es una prueba de ejecución nativa Windows.
