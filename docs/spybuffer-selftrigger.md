# Coldbox · Diagnóstico de self-trigger por spybuffer

Esta variante de `e8faa9a` reserva doce trazas de spybuffer para observar la salida del CFD de cada SiPM. La sustitución es fija en esta imagen. Se conserva el ADC original como entrada del procesamiento de los 40 canales. Los canales de diagnóstico dejan de mostrar su propio ADC, incluso durante pruebas con patrones del AFE.

## Canales de placa

Cada columna de canales se lee en el mismo orden. Por ejemplo, el canal 18 conserva su waveform y el 22 muestra su decisión de disparo.

| AFE de placa | ADC SiPM | Trigger digital | Banco interno PL |
| --- | --- | --- | --- |
| 0 | 0, 1, 2, 3 | 4, 5, 6, 7 | 0 |
| 1 | 8, 9, 10, 11 | 12, 13, 14, 15 | 4 |
| 2 | 18, 19, 20, 21 | 22, 23, 16, 17 | 3 |

El cliente utiliza canales de placa. El servidor ya aplica la permutación de bancos. Los AFE 3 y 4, los cinco canales de trama y las marcas de tiempo conservan su contenido.

## Interpretación de la captura

- Habilitar el self-trigger en los canales de origen y configurar sus umbrales, polaridad y compensación. La máscara de 40 bits para los doce SiPM es `0x00003C0F0F`. El valor de reset de `core_chan_enable` es cero. El firmware no fuerza ningún ajuste.
- Solicitar tanto los ADC como las trazas digitales en la misma ventana. Para los doce pares basta con leer los canales de placa 0 a 23.
- La RAM almacena `0x0000` o `0xFFFC`. Al extraer los bits 15 a 2, el cliente obtiene 0 o 16383.
- La decisión es `triggered_i_module` en `trig_xc.vhd`, antes del OR con timing y de los 64 ciclos de retardo de la ruta normal. La captura conserva el ancho del pulso y la latencia del algoritmo. El retardo de pretrigger del spybuffer es común a ambas trazas.
- La fuente de captura sigue siendo configurable. Un evento de timing puede abrir la ventana e incrementar `TCount` sin generar un pulso en la traza digital. Si coinciden timing y CFD, el OR puede producir un solo flanco. Además, el contador puede incluir eventos fuera de la ventana.

## Verificación local

Con Vivado 2024.1 en el PATH, ejecutar desde la raíz del repositorio en PowerShell.

```powershell
./scripts/windows/test_spy_selftrigger.ps1
```

La prueba usa el procesamiento real del canal 18 con una entrada sintética, el contador y las RAM de spybuffer. Abre la captura con timing, comprueba el pulso del canal 22 y recorre las 40 entradas de diagnóstico con pulsos independientes. Lee los resultados por AXI. Los productos de simulación quedan en `build/spy-selftrigger-xsim/`.

El flujo de Vivado deriva el identificador de firmware de los primeros siete dígitos del commit. Para distinguir esta imagen del spybuffer original, generar el bitstream desde un commit propio de esta variante.
