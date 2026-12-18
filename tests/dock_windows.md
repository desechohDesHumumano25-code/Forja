# Regresión de paneles nativos en Windows

Usá Godot 4.7.2 y PowerShell 7.4 o posterior en un escritorio interactivo. Desde la raíz del proyecto, con Windows al 100 %, ejecutá

```powershell
pwsh -NoProfile -File .\tests\dock_windows.ps1 -Godot "C:\Godot\Godot_v4.7.2-stable_win64.exe" -Scale 100
```

Repetí al 125 % con `-Scale 125`. El argumento comprueba los DPI de las ventanas en cada pulsación. Omitilo para usar la escala actual. El script no cambia la configuración de Windows. Si godot.exe está en PATH podés omitir -Godot.

La prueba usa el mouse real. Dejá el escritorio desbloqueado, sin superposiciones y con espacio para la ventana principal de 1320 × 850 y los paneles. Se probó en 1920 × 1080. No uses el mouse durante el recorrido. Escape cancela la prueba. La X se pulsa sobre la barra de título estándar de Windows. El lanzador importa una copia temporal y usa un perfil aislado.

El controlador abre el editor en Animación, prueba un clic corto y una pulsación prolongada en un hueco de cada panel. Antes de mover el puntero comprueba que la ventana sea nativa y el marco esté activo. Suelta fuera, arrastra la cabecera al marco y exige un único acople con la distribución original. Repite la separación con un arrastre desde otro hueco, comprueba que el punto elegido sigue bajo el cursor y regresa al marco desde el cuerpo del panel. También prueba Acoplar, la X, el campo de búsqueda, el JSON, los cuadros y el historial.

El lanzador pulsa y suelta el botón en una misma llamada para el clic corto de 150 ms. El registro muestra la duración de inyección (`sent_ms`) y el intervalo observado por Godot (`received_ms`). La prueba exige ambos eventos, comprueba que el panel sigue acoplado después del plazo de 650 ms y se detiene si el clic falla.

El éxito requiere código de salida 0 y `DOCK_WINDOWS PASS` con señales [0, 0, 1, 1, 2, 2] (un retorno por gesto). Ante un fallo, revisá en la consola el panel, las coordenadas y los DPI. La prueba embebida de editor/__qa_dock_hold.gd sigue disponible por separado.
