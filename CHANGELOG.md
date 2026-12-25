# Changelog / Historial

## Código, todavía sin ejecutable nuevo / Source only, no new executable yet

- ES: Abrir pregunta antes de descartar cambios. Cada ventana tiene su autoguardado y su carpeta MCP; lo que quede de una ventana cerrada está en Archivo → Recuperar sesiones.
- EN: Open asks before discarding changes. Each window has its own autosave and MCP folder; work left by a closed window is in File → Recover sessions.
- ES: en reposo usa 0,8 % de un núcleo (antes, 24 %) y el autoguardado va en segundo plano. Reproducir sigue a 61 cuadros por segundo.
- EN: idle use is 0.8% of a core (was 24%) and autosave runs in the background. Playback stays at 61 fps.
- Probado en Windows con pruebas automáticas; falta el uso a mano. La separación entre ventanas funciona solo en Windows. / Checked on Windows with automated tests, not yet by hand. Window separation works only on Windows.

## Dibujo y paneles flotantes / Drawing and floating panels

- ES: separá RIG, Propiedades y Claves arrastrando un hueco o manteniéndolo pulsado. El marco indica dónde acoplar.
- EN: detach Rig, Properties and Keys by dragging or holding an empty area. An outline marks the docking target.
- ES: lazo, paleta de 30 colores, líneas con Shift+clic, atajos configurables y dos tutoriales.
- EN: pixel lasso, 30-color palette, Shift-click lines, configurable shortcuts, and two tutorials.
- 28/28 pruebas de paneles en Linux / headless Linux dock checks. [Windows QA](tests/dock_windows.md).

## 0.9.8-beta.3-retoque-qa — candidata privada / private candidate

- Retoque no destructivo de un píxel en un solo cuadro. Protege el agarre y conserva la textura fuente, el giro y los demás cuadros.
- El guardado, el PNG 1× y el exportador de planchas conservan la corrección.
- Non-destructive single-frame pixel retouch. The grip, source texture, rotation and other frames are preserved.
- Save, 1× PNG and atlas export preserve the retouch. See [QA notes](QA/CANDIDATA_RETOQUE_ES_EN.md) for platform coverage.

## 0.9.8-beta.3-mcp — mantenimiento

- Puente local opcional. El rechazo de un cuadro inválido no cambia el proyecto ni consume deshacer. Una aplicación válida habilita la limpieza de exportación y se puede deshacer.
- Configuración de arranque con el nombre correcto del puente por plataforma y perfil separado.

## 0.9.8-beta.2-lab31 — candidato privado

- Plancha conserva el lienzo y las posiciones originales a 1× en un proyecto vacío. Lee pivotes conocidos del archivo de metadatos validado contra el PNG y conserva su procedencia al guardar.
- Descontaminación RGB por pieza con selección, protección, previsualización y deshacer. La intensidad inicial es 0 %; la estimación experimental no se dispara sola.
- Textos ES/EN de Plancha y descontaminación. Identidad y perfil local aislados de la beta pública.
- No cambia el motor de animación ni la beta pública.


## 0.9.8-beta.1 — public beta candidate

- Range selection and key deletion with interpolation recalculation.
- Independent part chains and cycle-wide support fixing (0.9.7).
- Continuous preview, relative keyframe editing and workspace improvements (0.9.6).
- MCP schema includes dX, dY, dGiro, solo and anclar_hijos; source version aligned with supplied Windows binary.
- Bilingual introduction and updated distribution documentation.

No changes to the Godot editor executable were made during release preparation.
