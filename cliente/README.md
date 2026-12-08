# Cliente para Windows: enviar una carpeta sin usar el navegador

`enviar.ps1` coge una carpeta y la envía a tu servicio de Render. Después espera a que termine el agente y descarga el resultado en `<carpeta>\resultados\resultado-AAAAMMDD-HHMM\`, ya descomprimido.

## Instalación (una vez)

1. Copia `enviar.ps1` y `enviar.cmd` a una carpeta fija, por ejemplo `C:\generator-doc\`.
2. Haz doble clic en `enviar.cmd`. La primera vez te pide tres datos:
   - la URL del servicio, por ejemplo `https://generador-docs-xxxx.onrender.com`;
   - la clave de acceso (`API_ACCESS_KEY` de Render);
   - la plantilla por defecto, por ejemplo `lmsgi-supuestos`. Pulsa Intro si no quieres ninguna.

   Se guardan en `%APPDATA%\generator-doc\config.json`. La clave va cifrada para tu usuario de Windows. Para cambiarlas, ejecuta `.\enviar.ps1 -Configurar`.

## Cómo preparar la carpeta

| Fichero | Qué es |
|---|---|
| `indicaciones.txt` | Qué hay que hacer, escrito a mano. Por ejemplo, el enunciado copiado del papel. |
| `instrucciones.md` | Instrucciones más largas (opcional). |
| `plantilla.txt` | Id de la plantilla, si quieres otra distinta de la de por defecto (opcional). |
| todo lo demás | Documentación: PDF, apuntes, fotos JPG/PNG del papel o un `.zip`. Si el agente ya la tiene en memoria, no hace falta. |

Solo se envían los ficheros del primer nivel. La carpeta `resultados\` y los `.ps1` y `.cmd` se ignoran.

## Uso

- **Arrastrar y soltar:** arrastra la carpeta encima de `enviar.cmd`.
- **Desde PowerShell:**
  ```powershell
  C:\generator-doc\enviar.ps1 C:\pruebas\ut02
  C:\generator-doc\enviar.ps1 C:\pruebas\ut02 -Plantilla lmsgi-supuestos -Texto "UT02 · HTML y CSS. 2 supuestos de 90 minutos."
  ```
  Con `-SinDescomprimir` deja solo el `.zip`.

Mientras espera, muestra el estado y el tiempo que lleva. Al terminar no abre ninguna ventana: escribe en la consola la ruta donde ha dejado el resultado, el coste aproximado, los ficheros generados y el id de la sesión, por si quieres revisarla en platform.claude.com/sessions.

## Si algo falla

- **«El servicio respondió 401»:** la clave no es correcta. Ejecuta `.\enviar.ps1 -Configurar`.
- **«No se puede conectar»:** revisa la URL. El plan Free tarda hasta un minuto en despertar, y el script ya espera ese tiempo.
- **Nombres con `;`, `,` o comillas:** el script te pide que renombres esos ficheros antes de enviarlos.
- **Ventana que se cierra al hacer doble clic en el `.ps1`:** usa `enviar.cmd`. Ya incluye el permiso para ejecutar el script.
