# Forja · Dibujo y paneles flotantes / Drawing and floating panels

**Beta pública de código fuente / Public source preview** · Godot 4.7.2 · **Sax** · GPL-3.0

**Modularidad ante todo.** Dibujo y Animación comparten un proyecto, pero no obligan a usar los mismos paneles.
**Modularity first.** Drawing and Animation share the project without forcing the same panel layout.

## Descargar para Windows x64 / Download for Windows x64

**Para abrir Forja sin instalar Godot, descargá uno de estos paquetes de Windows.** Extraé todo el ZIP en una carpeta nueva antes de abrir el `.exe`. El botón «Code → Download ZIP» y los archivos «Source code» contienen solo código fuente.

| Uso / Purpose | Descarga directa / Direct download | Abrir / Launch |
| --- | --- | --- |
| Candidata de exportación Godot (sin MCP) / Godot export test (no MCP) | [Windows x64 · ZIP con EXE](https://github.com/desechohDesHumumano25-code/Forja/releases/download/v0.9.8-beta.3-export-qa/Forja_Candidato_Exportacion_Windows_x64.zip) | `Forja_Exportacion_QA.exe` |
| Editor Beta 3 compatible con MCP / MCP-compatible Beta 3 editor | [Windows x64 · ZIP con EXE](https://github.com/desechohDesHumumano25-code/Forja/releases/download/v0.9.8-beta.3/Forja-v0.9.8-beta.3-Windows-x64.zip) | `ForjaBeta3MCP.exe` |
| Puente opcional para Codex / Optional bridge for Codex | [Windows x64 · ZIP con puente](https://github.com/desechohDesHumumano25-code/Forja/releases/download/v0.9.8-beta.3/Forja-v0.9.8-beta.3-MCP-Windows-x64.zip) | Extraé `ForjaMCP.exe` junto al editor Beta 3 / Extract next to the Beta 3 editor |

**To run Forja without installing Godot**, use one of the Windows packages above, extract the entire ZIP, and open the listed executable. The export test has no MCP support. The bridge alone is not the editor. «Code → Download ZIP» and «Source code» are source-only downloads.

Los paquetes publicados corresponden a sus respectivas versiones. Las instrucciones de abajo son para probar **el código de esta rama**, no para instalar el paquete de Windows. / The published packages match their tagged versions. The instructions below are for testing **this branch's source**, not installing the Windows package.

## Español · probar el código de esta rama

1. Descargá el código fuente de esta rama, extraelo en una carpeta nueva y abrí `editor/project.godot` en Godot 4.7.2.
2. Pulsá F5. Probá con una copia de tu proyecto. Esta publicación no incluye un EXE nuevo; el portátil anterior no incorpora estos cambios.
3. En un hueco de RIG, Propiedades o Claves, arrastrá para separar el panel, o mantené pulsado unos 650 ms. Volvé a arrastrarlo al marco o usá **Acoplar**. Un clic corto sin arrastre no separa el panel.

También incluye lazo de píxeles, líneas con Shift+clic, paleta de hasta 30 colores, atajos configurables, vista flotante 1:1 y dos tutoriales. El ejercicio de Capacidades agrega Reposo y Caminata editables a la práctica, sin modificar tu proyecto.

**Pruebas:** 28/28 comprobaciones de paneles en Godot 4.7.2 en Linux sin interfaz gráfica. La [prueba nativa de Windows](tests/dock_windows.md) se incluye para 100 % y 125 %. Falta confirmar de forma independiente el clic corto de RIG al 125 % con esta misma revisión.

## English · test this branch's source

1. Download the source from this branch, extract it into a new folder, and open `editor/project.godot` in Godot 4.7.2.
2. Press F5. Try it with a copy of your project. This preview does not ship a new Windows executable; earlier portable builds do not contain these changes.
3. Drag an empty area of Rig, Properties, or Keys to detach the panel, or hold for about 650 ms. Drag it back to the outlined area or click **Dock**. A short click without a drag leaves it docked.

Also includes a pixel lasso, Shift-click lines, a 30-color drawing palette, configurable shortcuts, a floating 1:1 preview, and two tutorials. The hands-on tutorial adds editable Idle and Walk cycles to the practice project without modifying yours.

**Tests:** 28/28 dock checks passed using Godot 4.7.2 in headless Linux. The [native Windows regression](tests/dock_windows.md) covers 100% and 125% scaling. The short Rig click at 125% still needs independent confirmation on this exact revision.

[Changelog / Historial](CHANGELOG.md) · [Build / Compilación](BUILD.md) · [License / Licencia](LICENSE)

## Seleccionar cuadros en 0.9.8

En Claves, hacé clic en un número y Shift+clic en otro. El rango incluye los dos extremos y todas las piezas. Supr o Quitar elimina las claves y recalcula la interpolación sin acortar el ciclo ni borrar pintura por cuadro. Esc cancela la selección. Ctrl+Z recupera las claves en un paso. Para mover o copiar una clave individual, arrastrá el rombo sin o con Shift.

## Piezas independientes en 0.9.7

En Animación, abrí la cadena de cada pie antes de mover el torso. La compensación conserva su trayectoria por cuadro aunque cambie la curva del torso. Guardá el JSON para conservar las cadenas abiertas. Los proyectos anteriores desconocen ese estado.

Para corregir un ciclo existente, elegí un cuadro con el pie bien colocado, seleccioná ese pie y usá Propiedades → IK y apoyo → Fijar pieza en todo el ciclo. Repetí con el otro pie. Esto reemplaza posición y giro de esa pieza en todo el ciclo activo, agrega claves de compensación y abre la cadena. Ctrl+Z deshace una pieza. Usalo en Idle, evitá aplicarlo a un ciclo donde el pie deba levantarse. Fijar IK hasta es otra operación que ajusta las articulaciones.

## Animación en 0.9.6

La vista continua dibuja cada pieza con su posición y giro decimales. Usá zoom para percibir desplazamientos pequeños. El botón 1× de la barra superior muestra los píxeles finales. Ver filtros en lienzo también activa esta vista. Revisión, Edición por cuadro y exportación conservan el render a resolución nativa. El selector de velocidad junto a FPS solo controla la reproducción.

Con Ctrl+B probá `F5: Torso | dY:1 | solo:1`. dX, dY y dGiro parten de F1. X, Y y Giro siguen siendo absolutos. solo:1 compensa a los hijos mediante claves durante el intervalo. También funciona con set_keyframes. El puente MCP de esta candidata anuncia estos campos en el esquema de herramientas.

El lápiz en Claves edita nombre y número. F4 permite editar los datos del ciclo. Volvé a pulsar Retoque para salir. Ctrl+O abre el selector de proyectos JSON. Con cambios pendientes aparece un aviso cada diez minutos. Más tarde lo cierra sin guardar.

## Idiomas

Desde **ES / EN** o **Ventana → Idioma** podés cambiar de idioma sin reiniciar. Se recuerda en esta computadora. Para crear una traducción copiá `Idiomas/es.json`, seguí `Idiomas/LEEME.txt` y elegí **Recargar idiomas**. Las entradas faltantes se muestran en español.


Editor de animación 2D por piezas para pixel art. Descomprimí el paquete de Windows x64 y abrí **Forja_Retoque_QA.exe**. El editor funciona por sí solo. Para usar MCP, compilá por separado el puente opcional (ver BUILD.md) si no está incluido.

## Transformar una pieza en Retoque

- **Lienzo** muestra ocho tiradores. Arrastrá un borde para agregar espacio transparente solo de ese lado o una esquina para cambiar dos lados. El recorte se detiene en el contenido salvo que mantengas Shift. Al agregar espacio arriba o a la izquierda se compensa el pivote.
- **Selección** permite marcar un rectángulo, moverlo desde el interior y estirarlo desde los bordes. Los cambios quedan dentro del lienzo. Para ensanchar una correa de 1 a 2 píxeles, primero agregá una columna a la derecha en Lienzo, confirmá y después estirá la selección.
- Con el foco en la selección, Ctrl+C copia, Ctrl+X corta, Ctrl+V pega desde la esquina superior izquierda, Ctrl+D duplica para arrastrar y Supr borra. El portapapeles de píxeles es interno.
- Revisá el personaje a la izquierda. Enter o ✓ aplica, Esc o × descarta. Confirmá antes de cambiar de pieza o herramienta, porque se descarta la previsualización pendiente. Cada confirmación se deshace con Ctrl+Z y se recupera con Ctrl+Y.
- F2 renombra la fila seleccionada, incluso si el puntero quedó sobre otra.

## Espacios de trabajo · 0.9.6

El nombre del archivo aparece junto a FORJA. Un asterisco indica cambios pendientes de guardar en el JSON. El autoguardado de recuperación conserva el aviso. Pasá el mouse sobre el nombre para ver la ruta completa.

- **Retoque (F3)** abre el editor de piezas. Los cambios del PNG original se ven en todos los ciclos.
- **Animación** reúne las herramientas de pose, incluido Orden Z (D). Los controles de reproducción, velocidad, bucle y FPS están junto a Claves. Abrí Ciclos para guardar, remuestrear o pegar texto. F4 abre el organizador.
- **Edición por cuadro** edita únicamente el cuadro actual. N y U eligen Pincel y Goma. Cuentagotas toma una muestra de un píxel visible. En Dibujo, la paleta guarda hasta 30 colores de pincel independientes de la paleta del proyecto. + añade el color actual; se pueden quitar sin cambiar el PNG. Esc vuelve a Mover desde Pincel o Goma.
- **Revisión** amplía la vista del ciclo. Espacio reproduce y pausa. Filtros alterna la previsualización. Revisar abre la hoja completa antes de exportar.

Arrastrá el borde interior de cada panel para cambiar su tamaño. Un doble clic en el separador recupera la medida predeterminada. Las flechas de las cabeceras ocultan cada panel. Usá la pestaña del borde para recuperarlo. Al cerrar un panel que tenía el foco, las flechas vuelven a actuar en el lienzo.

| Atajo | Panel |
| --- | --- |
| F6 | RIG |
| F7 | Propiedades |
| F8 | Claves |
| Tab | Todos los paneles y su combinación anterior |
| Shift+Tab | Solo los laterales |

Cada espacio recuerda sus paneles. La aplicación inicia en Animación. En **Ventana → Guardar distribución personalizada** podés guardar una configuración con nombre y recuperarla desde **Mis distribuciones**. Restaurar distribución restablece el espacio actual. Los ajustes de interfaz, tema y archivos recientes se guardan localmente en `user://espacios.cfg`, aparte del JSON.

Encontrá los archivos recientes y la Carpeta MCP en Archivo, los controles de guías en Ver, Tema (T) en Ventana y Tutorial, Atajos (F1) y Documentación en Ayuda.

## RIG y guías

El rombo dorado junto al nombre indica los hijos directos, incluso con ramas plegadas, filtros o piezas ocultas. Pasá el mouse por el nombre para consultar el total de descendientes y la escala de importación.
 
En el árbol del RIG o en Retoque, Ctrl+C copia las piezas seleccionadas y Ctrl+V crea copias independientes con sus claves. Seleccioná también los hijos que quieras duplicar. Ctrl+Z deshace el pegado completo. Al animar en el lienzo estos atajos siguen copiando y pegando poses.

**Cuadrícula (H)** se activa en Guías o Ver. Cada celda equivale a un píxel del lienzo. Se muestra desde 300 % y desaparece al reproducir o entrar en Revisión. Es independiente de Centro y queda fuera de la exportación.

**Centro** o **C** muestra y oculta los ejes de simetría del lienzo. En 200×150 se cruzan en X=100 e Y=75. Se ocultan al reproducir y quedan fuera de los archivos exportados. Son una referencia visual y no ajustan la posición de las piezas.
 
Los proyectos nuevos empiezan con un único Root visible. El primer PNG ocupa el lugar reservado para la pieza inicial.

Una caja sutil delimita la pieza seleccionada mientras navegás el árbol. Se oculta al salir del RIG o reproducir y queda fuera de los archivos exportados.

Con Mover (G) o las flechas, agarrar cualquier pieza desplaza todo el conjunto conectado. Cada pieza con padre tiene una cadena propia, incluso si no tiene hijos. Abrila para mover su rama sin mover al padre ni a sus hermanos. Volvé a cerrarla para mover el conjunto. La bifurcación ancla o desancla todos los descendientes de la pieza, incluso los que están plegados u ocultos. La cadena de la cabecera hace lo mismo para todo el RIG. Si hay vínculos abiertos, el primer clic vuelve a anclarlos. El giro conserva su pivote. En Retoque (F3) podés ajustar la posición local de cada pieza.

Las flechas siguen el foco. En el RIG, ↑ y ↓ recorren las filas visibles y se detienen en los extremos. Enter abre o cierra la rama seleccionada. ← pliega o sube al padre y → despliega o entra en la rama. Hacé clic en el árbol para recorrerlo y en el lienzo para mover la pieza de a un píxel.

El ojo oculta la pieza y sus descendientes anclados en el editor. Con la cadena abierta, el ojo controla solo esa pieza. Si desanclás Pierna, podés ocultarla sin ocultar Pie. Ocultar Muslo también deja visibles Pierna y Pie. Al anclar de nuevo se aplica la visibilidad de la rama, incluso si el padre ya estaba oculto. Al mostrarla de nuevo, las piezas ocultas individualmente conservan su estado. El ojo maestro puede volver a mostrar todo. La visibilidad del editor no cambia la exportación.

Arrastrá una pieza sobre la fila de otra para vincularla, fuera de los botones. La barra inferior muestra el destino. Soltala sobre la raíz, debajo de las filas o a la derecha de su propio nombre para dejarla en la raíz. Conserva sus hijos. Ctrl+Z deshace el cambio.

## Interfaz y espacio de trabajo

Arrastrá el separador vertical con tres puntos entre el RIG y el lienzo para cambiar el ancho del árbol. Tab oculta y muestra los paneles sin perder ese ancho durante la sesión. La herramienta activa usa el color del tema y el cuadro actual se destaca en la regla. Las confirmaciones de guardado y exportación aparecen abajo.

## Renombrar piezas · 0.8.4

Hacé doble clic en el nombre para editarlo en la misma fila del RIG. Enter o un clic afuera confirma y Esc cancela. F2 abre una ventana para la fila seleccionada. Renombrar desde el menú contextual usa la fila donde hiciste clic. Enter confirma y Esc cancela. Ctrl+Z deshace el cambio. En esta versión histórica el puente MCP seguía en 0.8.2-beta.1.

## Novedades de 0.8.2

- En Transformación → Rotación, Fina, Estable y Curva usan una grilla interna de 6×6 para reconstruir esquinas en piezas nativas 1× compatibles. Auto conserva Exacta para esas piezas. Probá Estable para comparar el movimiento con Nítida.
- Pasá el mouse por el nombre en el RIG para consultar la escala de importación y el tamaño del bloque detectado.
- Pulsá 1:1 para ver el lienzo a tamaño real en una ventana flotante que sigue la animación.
- **Agregar pieza** importa todo el PNG como una sola pieza. **Plancha** permite elegir las piezas de un PNG con fondo transparente. Los píxeles que se tocan en diagonal forman una sola pieza. Se conservan las islas de un píxel. Las piezas se importan centradas y pueden superponerse. Ctrl+Z deshace el lote. Límites de 4.194.304 píxeles, 256 islas, 8.388.608 píxeles sumando los recortes y 64 piezas en el proyecto.
- En Paleta y exportación, cargá tu GPL y pulsá Validar paleta del ciclo. Cuenta los píxeles visibles fuera de paleta por RGB en todos los cuadros antes de la limpieza. Cargar la GPL desactiva la limpieza. Para máxima fidelidad dejá también desactivada la limpieza de uniones. La limpieza opcional puede rellenar huecos. Reserva #B000B0, #FF00FF y #FF90FF para equipo.
- MCP 0.8.2-beta.1 incluye rotation_modes en get_rig_info. Para cambiar una pieza en todos los ciclos usá set_rotation_mode con `{"bone":0,"rotation_mode":5}`. Los modos son 0 Auto, 1 Exacta, 2 Directa, 3 Nítida, 4 Fina, 5 Estable y 6 Curva.

## Variantes de giro · 0.8.1

En Transformación → Rotación, A · Fina calcula esquinas con una grilla más detallada en dibujos ampliados. B · Estable agrega un desplazamiento de muestreo de una fracción de píxel cerca de los múltiplos de 90° para repartir los cambios. C · Curva combina ese desplazamiento con un recorte curvo de las esquinas. Para fuentes de más de 65.536 píxeles estas variantes omiten la reconstrucción de esquinas para limitar el uso de memoria.

Auto y Nítida siguen iguales. Los modos experimentales son por pieza y se guardan en todos los ciclos. Para abrir un archivo en 0.8.0 guardá una copia con las variantes A/B/C cambiadas a Nítida. Usá una copia de tus proyectos al probar.

## Giro 2D · 0.8.0

Seleccioná una pieza en RIG y abrí Transformación → Rotación. El cambio alcanza todos sus ciclos. Se puede deshacer y se guarda en el JSON. Los archivos anteriores se abren en Auto.

- Auto reconoce ampliaciones exactas de bloques 2×, 3× y 4× hasta un megapíxel. Si los bloques ocupan al menos dos píxeles de salida usa Nítida. En los demás casos conserva Exacta.
- Exacta conserva el método de la 0.7.3, útil para detalles aislados a escala nativa.
- Directa usa el vecino más cercano con el giro calculado en un solo paso.
- Nítida reconstruye esquinas por coincidencia de vecinos sin interpolar colores. Puede variar el área de la silueta. En fuentes de más de 131072 píxeles usa Directa para limitar memoria. Para preservar todos los colores dejá desactivados los filtros de exportación.
- Los cuatro modos mantienen la ruta original de traslado y giros en múltiplos de 90°. Para conservar la apariencia previa en un PNG ampliado usá Exacta.

## Edición a escala · 0.7.3

- Abrí una copia de tu JSON. En F3 cada punto modifica un bloque completo de 2×2, 3×3 o 4×4 si las dimensiones son múltiplos exactos de la escala de importación. **Editar PNG original** permite volver a trabajar sobre cada subpíxel. Los PNG sin bloques exactos se editan en resolución de origen. Los trazos se guardan al soltar y se pueden deshacer.
- En el lienzo, **Original** muestra la composición con los retoques del cuadro y sin filtros de limpieza. En Paleta y exportación, **Ver filtros en lienzo** previsualiza los filtros configurados. La revisión permite quitar ambos filtros antes de confirmar. Esto evita que la paleta modifique los colores o que la limpieza rellene huecos intencionales.
- Los retoques por cuadro permanecen en coordenadas del lienzo. Para que una marca siga al hueso, pintala en F3. Usá zoom entero y apagá la vista del cuadro anterior para comprobar la silueta.
- El render reutiliza cada pieza transformada al desplazarla. Se conserva el formato JSON. Verificación en Godot 4.7.2 sobre Linux, con el paquete de Windows cargado como main-pack. No se probó en Windows nativo.

## Fidelidad del sprite · 0.7.2

- Importá a 1× para trabajar a resolución nativa. Usá 3× solo si el original está ampliado al triple. Las piezas nuevas aparecen por encima de las anteriores.
- Guardá una copia del JSON anterior. Si una pieza quedó diminuta, hacé clic derecho sobre ella en RIG y elegí **Restaurar tamaño PNG 1×**. También vuelve a 100 % de escala. Ctrl+Z deshace el ajuste. Las escalas guardadas se respetan al abrir.
- Al comparar píxeles usá zoom entero desde 100 %, sin limpieza de uniones ni paleta automática. La traslación se ajusta a la grilla al dibujar. Los giros oblicuos todavía pueden producir escalones.
- Arrastrá una pieza sobre su nuevo padre o Root. Para quitar una pieza con hijos, mové primero los hijos. El menú contextual también permite duplicar y renombrar.
- F3 abre el editor de piezas. Usá Ctrl+rueda para ajustar la brocha o Ctrl+clic para agrandarla. Soltá el botón para confirmar el trazo. **Desacoplar** abre una ventana independiente. Esc vuelve al editor. Los retoques por cuadro se encuentran en Retoque.


## Borrar claves por cuadro · 0.7.1

Hacé clic en el número de la regla o pulsá 1–9 para seleccionar una columna. Supr o Quitar elimina todas sus claves, incluso las de pistas ocultas o plegadas. Ctrl+Z restaura la columna. Esc cancela la selección. Un clic en una pista vuelve a la edición individual. Se conservan la duración y los retoques. Las pistas sin claves mantienen su pose fija hasta que vuelvas a editarlas.

## Ciclos personalizados · Beta 0.7

1. Pulsá **+ Ciclo** en la línea de tiempo o **F4 → + Nuevo**. Elegí Personalizado o una plantilla. Idle, Walk, Attack, Death, Run, Salto y Daño sugieren nombre, cuadros, FPS y bucle. El ciclo empieza con la pose visible en el editor. Para reutilizar un movimiento, seleccioná el ciclo de origen y pulsá **Duplicar**.
2. Escribí un nombre y un número positivo único. Los números ordenan la lista y pueden tener saltos. Cada ciclo tiene entre 1 y 600 cuadros, entre 1 y 60 FPS y su propio bucle. Pulsá **Crear y abrir**.
3. En **Ciclos** seleccioná una fila para modificarla y pulsá **Aplicar y abrir**. Hacé doble clic para abrir sin aplicar el formulario. Si recortás, se pide confirmación. **Eliminar** permite borrar un ciclo mientras quede otro. Podés deshacer desde el editor.
4. Las claves, curvas y correcciones de cuadro se copian por separado. El rig y las imágenes de las piezas siguen compartidos. Forja conserva la edición actual al cambiar de ciclo. **Ctrl+S** guarda el proyecto completo. Al abrir un JSON anterior, los ciclos sin número se numeran automáticamente. Guardá una copia si necesitás volver a la versión anterior.
5. **Exportar** toma el ciclo activo. Los nombres de archivo llevan su número y nombre adaptado al sistema de archivos, por ejemplo 07_Correr_con_carga_hoja_nativa.png. El JSON incluye numero_ciclo y animacion. El cliente MCP puede consultar ciclos en get_rig_info y omitir action para exportar el activo con su nombre. Las cuatro etiquetas antiguas explícitas de MCP conservan sus prefijos originales.

## Línea de tiempo

- **FIN** define el último cuadro entre 1 y 600. Escribí 120 y pulsá Aplicar. También podés hacer doble clic en la regla después del final. Alargar mantiene las claves y los FPS. Acortar pide confirmación y elimina los retoques y las claves posteriores.
- **FPS** indica cuadros por segundo. Con 120 cuadros a 40 FPS el ciclo dura 3 segundos. Vista modifica solo la velocidad de previsualización. El atajo Shift+D sigue remuestreando exclusivamente entre los formatos de 8 y 40 cuadros y cambia los FPS.
- Con el botón central apretado, arrastrá en la regla, las pistas o la barra inferior para desplazarte en ambos ejes sin mover claves. **Zoom** o Ctrl + rueda modifica la escala temporal. Shift + rueda o la barra inferior desplaza la regla horizontalmente. Ver ciclo encuadra toda la animación. Arrastrá por los números para recorrer la pose. La reproducción sigue el cursor.
- **Rombos** indican claves reales. Con dos claves lineales en F1 y F5, Forja calcula F2, F3 y F4. La curva de salida se elige en la primera clave. Con Bucle apagado se sostiene la última pose. Activado interpola de vuelta a la primera. La curva hold mantiene la pose hasta la próxima clave.
- **Texto y MCP** amplían el ciclo hasta la última clave solicitada conservando los FPS. Para ver todos los cuadros en Revisión usá el desplazamiento vertical.
- El límite de exportación de una sola hoja es de 8192 × 16384 y 67.108.864 píxeles en total. Con celdas grandes reducí la duración o el tamaño de celda. Guardá una copia del JSON antes de abrir ciclos largos en versiones anteriores, que solo admiten 8 o 40 cuadros.

## Retoque y revisión

**Ojo maestro.** En la cabecera de RIG ocultá todo con un clic. Si hay alguna pieza oculta, el botón vuelve a mostrar todas. Esto solo afecta la vista de trabajo.

**Retoque (F3).** Abrí un proyecto o usá Nuevo y Abrir PNG. Elegí la escala del archivo antes de agregarlo. Seleccioná una pieza en RIG. En el lienzo del personaje, G y los campos X/Y ajustan la posición base para todos los ciclos. P corrige el pivote y el menú Padre cambia la jerarquía. R sigue girando la pose del cuadro actual. A la derecha del personaje, pintá o borrá directamente sobre la pieza aislada. El PNG modificado queda integrado en el proyecto y se usa en todos los ciclos. El archivo externo permanece intacto. Volvé a Animación para crear claves de posición.

**Revisión de hoja.** Guardar ciclo, Revisar y Exportar abren la galería completa con una miniatura de la distribución real del PNG. Elegí una celda o usá las flechas izquierda y derecha. La goma vuelve transparente el píxel final. El rombo indica retoques. Restaurar cuadro elimina todos los trazos de esa celda. La opción de uniones oscuras afecta a todo el proyecto al confirmar. Esc descarta los cambios de la revisión. Ctrl+Z y Ctrl+Y funcionan dentro de la revisión.

En ambos editores de píxeles usá clic izquierdo para dibujar, derecho para tomar color, rueda para ampliar, botón central para desplazar y Ajustar para centrar.

**Guardado.** Confirmar la revisión aplica los cambios al proyecto incluso si después cancelás la elección de carpeta. Guardar ciclo actualiza el ciclo dentro del proyecto. Usá Ctrl+S para escribir el JSON. La exportación automatizada MCP y el PNG individual siguen siendo directos. Terminá la revisión antes de usar MCP.

## Tu primer ciclo

El tutorial se abre una vez. Ayuda → Tutoriales → Capacidades lo repite y Esc vuelve al proyecto. Al completar los cinco pasos, Forja añade **Reposo** y **Caminata** como ciclos editables del proyecto de práctica y señala el selector de **Claves**. Elegí uno en el desplegable para abrirlo. Al volver, tu proyecto anterior sigue intacto. Chispa incluye 14 piezas y dos ciclos, Reposo y Saludo. Para editar una copia, abrí examples/Chispa.json y usá Ctrl+Shift+S.

1. Desplegá Torso, elegí Cabeza y arrastrá sobre los números de la línea de tiempo hasta el cuadro 5.
2. Pulsá R y arrastrá para inclinar la cabeza. Probá Q y E para ajustar de a un grado. Espacio reproduce o pausa y J/L cambia de cuadro.
3. El ciclo de 8 cuadros arranca a 10 FPS (0,8 s). Shift+D interpola a 40 cuadros y 40 FPS (1 s). Al reducir se conserva uno de cada cinco cuadros, incluidos sus retoques. Guardá una copia si querés conservar los intermedios.
4. Ctrl+S guarda el JSON. Ctrl+Z deshace y Ctrl+Y o Ctrl+Shift+Z rehace. F5 recarga el JSON abierto y pide confirmación si hay cambios.

## Edición

- Ctrl+O abre proyectos y Ctrl+I agrega PNG. El punto junto al nombre indica cambios. La recuperación automática usa %APPDATA%\ForjaBeta3MCP\sesion.json, separada del archivo de trabajo.
- Los valores iniciales son **M** para Mover, **R** para Rotar, **E** para Eje y **P** para Orden por profundidad. Consultalos y cambialos en Ajustes → Atajos de teclado. Cada flecha desplaza un píxel. Con Shift+clic sobre las piezas del lienzo armás un grupo para trasladarlo. Elegí Raíz para desplazar todo el rig en todos los cuadros. Volvé a elegir una pieza en el árbol para salir.
- El ojo oculta solo en la vista del editor. La cadena abierta mantiene quieta esa rama al trasladar el conjunto o girar su padre directo en el cuadro actual. Los dos ajustes son temporales.
- P ajusta el pivote. F espeja. D activa profundidad, arrastrá verticalmente o pulsá arriba y abajo. El valor Z mayor queda adelante, incluso entre padres e hijos. Los empates siguen el orden del proyecto.
- Arrastrá horizontalmente sobre los valores o sus etiquetas. Shift afina el ajuste. Escala % cambia el tamaño visual del PNG en todo el proyecto.
- Rueda para zoom, botón central para desplazar la vista, Inicio para encuadrar. En la barra superior, Guías permite elegir Círculo, Ejes, Centro y Cuadrícula. El ojo contiguo oculta las cuatro ayudas y restaura la combinación anterior. Tab oculta los paneles. F1 muestra atajos y T cambia de tema. Consultá Temas/LEEME.txt para crear otro.
- En Edición por cuadro, N pinta y U borra píxeles del cuadro final. La corrección queda fija al lienzo y se exporta. La limpieza de contorno reemplaza #09090B sobre otra pieza opaca usando color vecino. Revisá los detalles oscuros antes de exportar.
- Ctrl+B acepta una pieza por línea. El prefijo F cambia el cuadro para las líneas siguientes. Sin prefijo se usa el actual. El bloque reemplaza las claves intermedias de cada pieza entre los extremos indicados. Ctrl+Z revierte el bloque entero.

```text
F1: Cabeza | Giro:0
F6: Cabeza | X:0.5 | Y:-1 | Giro:-3
Torso | Z:8
```

Ctrl+E exporta hoja PNG, máscara de equipo, metadatos JSON, SpriteFrames .tres y escena .tscn. Mantenelos juntos al llevarlos a Godot.

## Puente MCP opcional

Abrí Forja, terminá la práctica y pulsá Ctrl+M. Copiá la entrada forja de mcp_forja.json a mcpServers en la configuración de tu cliente. Conservá las otras entradas. Reiniciá el cliente y probá get_rig_info. Si movés los ejecutables, actualizá la ruta. Usá una sola ventana de Forja y conectá únicamente clientes de confianza que puedan modificar el proyecto.

El puente Go espera hasta 60 segundos por solicitud local. Ofrece get_rig_info, set_rotation_mode, set_keyframes, render_frame, render_preview_gif, apply_palette_and_clean y export_godot_pack. Los índices de pieza empiezan en 0 y los cuadros en 1.

## Licencia

Copyright (C) 2026 Sax

Forja se distribuye bajo GNU GPL v3.0; el proyecto declara la misma licencia para su icono y el ejemplo Chispa. Podés usar, estudiar, modificar y redistribuir el programa según las condiciones de LICENSE. La licencia del editor no se aplica automáticamente a tus exportaciones; respetá los derechos y licencias de los recursos que utilices. Las licencias de Godot, Go, Inter y DejaVu se incluyen en licenses/. Para compilar desde las fuentes consultá BUILD.md.

## Organización del RIG

Con el árbol enfocado, Alt+← sube un nivel y Alt+→ convierte la rama en hija del hermano inmediatamente anterior. Alt+↑ y Alt+↓ cambian su posición entre hermanos, también en Claves, sin alterar el orden Z. Estas cuatro acciones están disponibles con clic derecho. Si un filtro oculta al hermano inmediato, quitá el filtro para mover la rama. No se permite que una pieza dependa de sí misma ni de sus descendientes.


## Herramientas para desarrollo / Developer tools

**Ctrl+Alt+Shift+F12** abre el panel de desarrollador. No hay botón ni menú.
En una copia editable, **Guardar y probar** primero valida el GDScript y luego abre una vista actualizada en otra ventana con una copia del proyecto actual. Escribir no ejecuta nada. Si la nueva vista no arranca, se restaura la fuente anterior. La sesión original y su historial siguen abiertos. La consola marca la línea si Godot la informa y conserva el borrador. El EXE exportado no modifica fuentes.

**Ctrl+Alt+Shift+F12** opens the developer panel. There is no button or menu entry.
In an editable source copy, **Save and preview** checks the GDScript and opens a fresh window with a copy of the current project. Typing runs nothing. If the new window cannot start, Forja restores the previous source. The panel marks the offending line if Godot reports one, and preserves your draft. Your original session and its undo history stay open. The exported EXE does not edit source files.
