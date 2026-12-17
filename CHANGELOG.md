# Changelog / Historial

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
