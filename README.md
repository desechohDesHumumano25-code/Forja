# Forja

Editor de pixel art y animación 2D por piezas. Creado por **Sax** con Godot 4.7.2. Código abierto bajo [GPL-3.0](LICENSE).

## Descargar

| Edición | Para qué sirve |
| --- | --- |
| **Estable · Windows x64** | Para el trabajo diario. Buscá **Forja · Dibujo a pieza** en [Releases](https://github.com/desechohDesHumumano25-code/Forja/releases). |
| **[Luz experimental](https://github.com/desechohDesHumumano25-code/Forja/tree/experimental/luz-nativa)** | Rama separada para probar materiales y luz en vivo. Puede contener errores: probá con copias de tus proyectos. No reemplaza la estable. |

### Empezar en Windows

1. En **Assets** de la edición estable, descargá `Forja_Dibujo_Pieza_QA_Windows_x64.zip`.
2. Extraé todo el ZIP en una carpeta nueva y abrí `Forja_Dibujo_Pieza_QA.exe`. No hace falta instalar Godot. **Source code** descarga solo el código.
3. En **Ayuda → Tutoriales** podés probar el editor sin tocar tu proyecto.

### Qué incluye la estable

- **Dibujo → Pieza:** al salir de Dibujo, lo que pintaste pasa a ser una pieza independiente del rig.
- **Cuadros y animación:** editá poses por piezas, organizá ciclos y exportá PNG, hojas de sprites o un paquete para Godot.
- **Referencia PNG:** cambiá escala y visibilidad en el lienzo; no intercepta clics ni se exporta.
- **Puente MCP opcional:** si lo necesitás, dejá `ForjaMCP.exe` junto al editor y usá **Ctrl+M** para generar su configuración. Forja funciona sin el puente.

## English

Forja is an open-source 2D pixel-art and rig animation editor by **Sax**, built with Godot 4.7.2.

- **Stable · Windows x64:** open [Releases](https://github.com/desechohDesHumumano25-code/Forja/releases), find **Forja · Dibujo a pieza**, and download `Forja_Dibujo_Pieza_QA_Windows_x64.zip` under **Assets**. Extract it to a new folder and run `Forja_Dibujo_Pieza_QA.exe`. Godot is not required. **Source code** does not include the executable.
- **[Experimental Lighting](https://github.com/desechohDesHumumano25-code/Forja/tree/experimental/luz-nativa):** a separate branch to try materials and live lighting. It may contain bugs. Use copies of your projects; it does not replace the stable build.
- Leaving **Drawing** turns your strokes into a separate rig part. The editor also supports pose editing, animation cycles, PNG and sprite-sheet export, and Godot packs. The optional MCP bridge is not required.

## Código fuente / Source

Abrí / Open `editor/project.godot` in Godot 4.7.2 and press **F5**.

[Historial / Changelog](CHANGELOG.md) · [Compilación / Build](BUILD.md) · [Licencia / License](LICENSE)
