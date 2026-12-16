# Forja Lab31: candidata privada

Base: HEAD de main y tag v0.9.8-beta.1 del repositorio oficial, ambos `c91f98ecaeb94b865dcbb55fea57350baed80f23`. Código de importación y descontaminación tomado de Lab31 SHA-256 `bc1c4dd0d62b8e92ef644d5eb59cd0deb8c75751780ee9dc2c9479f8f2ca1496`. No se incorporan mallas, dibujos ni paquetes de juego del laboratorio: se conservan los recursos de la base pública.

Ya existían el separador de piezas de Plancha y la animación continua. Se añade conservar las posiciones y el lienzo, validar el archivo lateral contra el PNG, distinguir la procedencia de pivotes y corregir RGB por pieza como una edición reversible. Un pivote sin metadatos verificables no se presenta como suministrado.

En Windows extraé el ZIP entero a una carpeta nueva y arrancá `ForjaLab31Candidate.exe`. Si tenés el ZIP de fuentes, importá `editor/project.godot` y pulsá F5 con Godot. No reemplaces la beta. Forja no usa su perfil de preferencias ni su carpeta MCP: si compilás el puente opcional, la ruta candidata es `%APPDATA%\ForjaLab31Candidate\puente`. Archivo → Carpeta MCP permite verificarla. El editor funciona sin el puente.

Antes de publicar: probar Windows nativo, el cambio ES/EN, Plancha 1× con y sin metadatos y después de guardar/reabrir, descontaminación al 0 %, cancelar, aplicar, Ctrl+Z/Y, y alfa y pivote sin cambios; probar un ciclo animado y exportación. Guardá los proyectos de prueba en otro nombre. Esta candidata no está publicada.
