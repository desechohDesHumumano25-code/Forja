# Forja · Retoque por cuadro / Frame retouch
**Candidata privada / Private candidate:** `0.9.8-beta.3-retoque-qa` · Godot 4.7.2

## Español

- **Para continuar:** usá la copia de Forja que ya abriste y probaste en Godot. No necesitás descargar ni aplicar otro parche. Si abrís el ZIP liviano desde cero, extraelo y elegí `editor/project.godot`. El portátil es una alternativa: extraé su ZIP completo y abrí `Forja_Retoque_QA.exe`.
- **Qué hace:** seleccioná la pieza en **Animación** y el número de cuadro; después abrí **Edición por cuadro → Retocar solo este cuadro** y hacé clic en su píxel y después en una celda vecina libre. Si cuesta apuntar, ampliá el lienzo. **Esc** cancela la selección y **Ctrl+Z** deshace. **Quitar movimientos** quita los desplazamientos de ese cuadro sin borrar sus pinceladas.
- **Límites:** funciona con escala de pieza del 100 %, importación 1× y rotación Exacta. No modifica el giro automático, la textura fuente ni el anclaje; no permite mover el punto de agarre. La limpieza de color o costuras puede dejar el retoque en pausa sin borrarlo.
- **Comprobado en Windows por Sax:** abrió la copia en Godot, movió un píxel de Calibre en el cuadro 2 y confirmó que Deshacer lo devolvió. No se verificó en Windows el portátil por separado ni se repitió ahí la exportación.
- **Comprobado en Linux con Godot 4.7.2:** 74 comprobaciones de retoque y 730 de regresión, sin fallos en esas suites. Pasaron además las comprobaciones RGBA y de anclaje. En Reposo y Saludo de Chispa, el cuadro 5 conservó el movimiento al recargar; la vista, el PNG y la celda de la plancha coincidieron píxel a píxel. Los otros siete cuadros de cada ciclo quedaron intactos y el banderín mantuvo su agarre en todos.
- **Estado:** lista para revisión como candidata privada. No se ha publicado ni reemplaza otra versión.

## English

- **To resume:** use the Forja copy already opened and tested in Godot. No new download or patch is needed. For a fresh setup, extract the source ZIP and open `editor/project.godot`. The alternative is to extract the entire Windows portable ZIP and run `Forja_Retoque_QA.exe`.
- **How it works:** select the part and frame in Animation; then open Frame Editing and choose the single-frame retouch tool. Click a pixel on that part, then an empty neighboring cell. Zoom in if needed. **Esc** cancels, **Ctrl+Z** undoes, and clearing retouch moves preserves ordinary brush strokes.
- **Scope:** supports 100% part scale, 1× import and Exact rotation. It does not change automatic rotation, the source texture or the attachment, and it protects the grip point. Color or seam cleanup can pause retouch moves without deleting them.
- **Windows evidence:** Sax moved a pixel in frame 2 of the Calibre example in Godot and confirmed Undo restored it. The portable executable and export have not been run separately on Windows.
- **Linux evidence (Godot 4.7.2):** 74 retouch checks and 730 regression checks passed, plus separate RGBA and attachment checks. In both Chispa cycles, the frame 5 edit survived saving to disk and reloading; the view, PNG and atlas cell matched pixel for pixel. The other seven frames and all grip positions were preserved in each cycle.
- **Status:** private QA candidate only. Nothing was published or replaced.

## Identificación / Artifact fingerprints

| Archivo / File | SHA-256 |
|---|---|
| `Forja_Retoque_Para_Abrir_en_Godot.zip` (idéntico a / identical to `Codigo_fuente_Forja_Retoque_QA.zip`) | `bb678351e08cf579848999b1f479f2e0ac32433507adb7d1359270935864383a` |
| `Forja_Retoque_Cuadro_Windows_QA.zip` | `f4df113be0a6a50d51c56199790fcf5a65aa54ef9d2340d32768bfd0a0a9a83e` |
| `Forja_Retoque_QA.exe` | `e043174c07d0626adb325f57bdd9b594b8f3797d3dd33faf1721bf95c28f97a4` |

La prueba de la plancha está en `QA/Chispa/__qa_chispa_retoque.gd` y su resultado en `QA/Chispa/resultado.log`. La prueba ampliada agrega cobertura, no modifica el editor ni exige volver a compilar el portátil.

The atlas regression is in `QA/Chispa/__qa_chispa_retoque.gd` with its results in `QA/Chispa/resultado.log`. It extends test coverage without changing the editor or requiring a new portable build.
