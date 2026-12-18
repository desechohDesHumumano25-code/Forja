# Compilar Forja / Build Forja

El ZIP de Windows listo para usar está en [Releases](https://github.com/desechohDesHumumano25-code/Forja/releases/tag/v0.9.8-beta.3-unificado-qa). Esta guía es para compilar desde el código fuente. Abrí `editor/project.godot` con Godot Standard 4.7.2 e instalá sus plantillas de exportación.

A ready-to-run Windows ZIP is available in Releases. This guide covers building from source. Open `editor/project.godot` with Godot Standard 4.7.2 and install the matching export templates.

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

Dejá `ForjaMCP.exe` junto al EXE del editor. Abrí Forja, pulsá **Ctrl+M** (Archivo → Carpeta MCP) y localizá **`mcp_forja.json`**. Usá el `command` y los `args` de ese archivo al configurar el cliente MCP local. No copies una ruta de perfil de otra edición. Dejá Forja abierto y empezá con `get_rig_info` en una copia: es una operación de lectura.

Keep `ForjaMCP.exe` next to the editor. Launch Forja and press **Ctrl+M** (File → MCP folder). Use the `command` and `args` in the generated **`mcp_forja.json`** to configure your local client. Do not reuse a profile path from a different build. Keep Forja open and start with the read-only `get_rig_info` on a project copy.

## Prueba automatizada opcional en Linux

Con el proyecto importado, desde la raíz y usando Bash

```bash
XDG_DATA_HOME=$(mktemp -d) FORJA_TEST=1 timeout 20 godot --headless --path editor -s "$PWD/tests/smoke.gd"
```

La prueba histórica `tests/workspaces.gd` espera que F7/F8 funcionen incluso con foco en un campo de texto. En esta revisión, devolvé el foco al lienzo para comprobar esos atajos.

Buscá PASS y comprobá que no aparezcan errores de script. El directorio temporal aísla el autoguardado.

Para ajustar la firma pública, cambiá solo la constante `AUTHOR` de `editor/main.gd`. El paso `sync_author.gd` sincroniza los créditos del README antes de empaquetar.

Distribuí Idiomas/ junto al ejecutable. En desarrollo se usa ../Idiomas desde editor/. Para probar ejecutá FORJA_TEST=1 godot --headless --path editor -s "$PWD/tests/languages.gd" con un perfil temporal.

## Prueba reproducible del puente (Linux x64)

Colocá Godot Standard 4.7.2 y el binario Linux `ForjaMCP` en la misma carpeta, con permisos de ejecución. Desde este repositorio ejecutá `python3 tests/mcp_e2e.py /ruta/absoluta/agodot-4.7.2` con Python 3. La prueba usa un perfil temporal y un proyecto de ejemplo. Su nombre de perfil fijo corresponde a la Beta 3 anterior: si el checkout usa otro perfil, ajustá el valor esperado en una copia de la prueba para que coincida con `config/custom_user_dir_name` en `editor/project.godot`. El EXE no depende de ese valor fijo de la prueba. Verifica negociación y las siete herramientas vía stdin/stdout, el rechazo sin mutación y deshacer la limpieza. No es una prueba de ejecución nativa Windows.
