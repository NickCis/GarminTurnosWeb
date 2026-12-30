# Turnos Web (Connect IQ)

Aplicación **Connect IQ** para relojes Garmin que permite **consultar entrenamientos** publicados en [Turnos Web Lite](https://play.google.com/store/apps/details?id=com.turnosweb.lite&hl=es_AR) desde la muñeca. Es un **cliente Garmin con funcionalidad reducida**: login, búsqueda del gimnasio, listado de planes/sesiones y visualización del detalle. Usa por defecto la **API web nueva** y cae automáticamente a la API vieja o móvil si el gimnasio no la tiene.

## Requisito previo: cuenta Turnos Web

Necesitas una cuenta activa en el servicio Turnos Web de tu gimnasio o centro (la misma que usarías con la app móvil oficial). Esta app de reloj **no sustituye** el alta ni la gestión completa del servicio; solo expone la consulta de entrenamientos.

- **Turnos Web Lite (Google Play):** https://play.google.com/store/apps/details?id=com.turnosweb.lite&hl=es_AR

En el reloj configurarás **dominio**, **usuario** y **contraseña** (los mismos datos de acceso al servicio).

## Funcionalidad

### Pantallas y navegación

1. **Configuración inicial** — Una misma vista con dos páginas: la primera es una explicación de pantalla completa (`Dispositivo > Apps > Turnos Web`) con indicador curvo de la acción Start; al bajar o presionar Start aparece la lista: **Buscar gimnasio** primero, luego dominio, usuario, contraseña, modo de API y **Continuar**. **Continuar** se muestra en gris con subtítulo rojo cuando falta un dato. Al subir desde el inicio de la lista se vuelve a la explicación. La búsqueda de gimnasio muestra una pantalla de carga, resultados con nombre/localidad y opción de reintentar si hay error de red.
2. **Lista de planes/programas** — Tras un login válido se obtienen los planes asignados (API nueva) o los programas (API vieja). El usuario selecciona uno con **Start/Stop**.
3. **Menú de semanas** — En la API nueva, el plan se divide primero en `Semana 1`, `Semana 2`, etc., marcando y enfocando la **semana actual**. Al entrar a una semana se listan sus sesiones con el **día** como subtítulo (`Lunes`, `Miércoles`, …) y se enfoca la sesión de hoy. En la API vieja se muestra directamente la lista de WODs con fecha.
4. **Detalle del entrenamiento** — Se muestran el título (una línea, con elipsis si es largo), la **hora** y el cuerpo de texto limpio (descripción + bloques de ejercicios en la API nueva; HTML limpiado en la vieja). En la API nueva, **Start** abre un menú con **Marcar como hecho**, que pide confirmación antes de guardar.

**Retomar:** si la app se cierra mientras se ve un entrenamiento, al reabrirla dentro de las 2 horas vuelve a ese entrenamiento. Volver con **Back** lo descarta.

**Atrás:** botón **Back/Stop** estándar del reloj.

**Menú (mantener Up/Menu):** **Actualizar**, **Iniciar sesión** (reautenticar), **Modo de API** (Auto/Nueva/Vieja/Móvil) y **Cerrar sesión** (borra caché y credenciales).

### Caché y conectividad

Todas las pantallas usan **cache-first / stale-while-revalidate**:

1. Mostrar de inmediato los datos guardados, si existen.
2. Consultar la red en segundo plano con el banner `Actualizando…`.
3. Si la red responde → guardar y reemplazar los datos.
4. Si falla y hay caché → mantener los datos y mostrar un banner (`Offline`, `No se pudo actualizar · datos guardados` o `Sesión vencida · datos guardados`).
5. Si falla y no hay caché → mostrar el error bloqueante.
6. Si falla el guardado en caché → avisar `No se pudo guardar la caché` sin perder lo que ya está en pantalla.
7. Si no hay sesión válida pero hay caché → abrir en modo **solo caché** con el banner `Sesión vencida · datos guardados`; el menú permite iniciar sesión.

La app distingue **error de login/autenticación**, **reloj sin conexión al celular**, **error de red** y **error del servidor**. La sesión de la API nueva usa token Bearer con refresh automático; la API móvil usa `app1`/`app2`.

### Idiomas

Español por defecto; también inglés. Cadenas en `resources/strings/` (inglés) y `resources-spa/strings/` (español), según el mecanismo estándar de recursos Connect IQ.

## API

Referencia completa de las tres generaciones de API (nueva `training`, vieja `entrenamiento` y móvil `pwa3`), autenticación, errores, caché y normalización: [docs/API.md](docs/API.md).

### Modos de API

| Modo | Comportamiento |
|---|---|
| `Auto` (por defecto) | Intenta `training`; si no hay datos, `entrenamiento`; por último `pwa3` |
| `Nueva` | Solo `training` |
| `Vieja` | Solo `entrenamiento` (web) |
| `Móvil` | Solo `pwa3` (compatibilidad) |

Se configura desde **Garmin Connect IQ → Ajustes → API de entrenamientos** o desde el menú del reloj. Cambiar de modo limpia sesión y caché para evitar mezclar formatos.

> **Privacidad:** no subas capturas HAR ni logs con `Authorization`, `token`, `app1`, `app2`, `password`, email o DNI. El `.gitignore` excluye `*.har`.

## Requisitos de desarrollo

1. **Garmin Connect IQ SDK** (`monkeyc`, simulador, `monkeydo`):
   - [Connect IQ SDK Manager / descargas](https://developer.garmin.com/connect-iq/sdk/)
2. Documentación útil:
   - [Guía del programador Connect IQ](https://developer.garmin.com/connect-iq/programmers-guide/)
   - [Referencia de la API (Monkey C)](https://developer.garmin.com/connect-iq/api-docs/)
3. **Clave de firma** del desarrollador en formato **DER PKCS#8** (`private_key.der`). No la subas a repositorios públicos:

```bash
openssl genrsa -out private_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in private_key.pem -out private_key.der -nocrypt
```

El proyecto ignora `private_key.der` y `private_key.pem` mediante `.gitignore`.

## Estructura del proyecto

```
source/           Código Monkey C
resources/        Recursos base (inglés) y ajustes Connect IQ
resources-spa/    Cadenas en español
docs/API.md       Referencia de endpoints
Makefile          Compilación y empaquetado Connect IQ
```

## Compilar

El `Makefile` apunta por defecto a una ruta de SDK bajo `~/.Garmin/ConnectIQ/Sdks/...`. Puedes sobrescribirla:

```bash
export SDK=/ruta/al/connectiq-sdk-lin-...
make build
```

`manifest.xml` se genera desde `manifest.template.xml` con el app id según el canal:

```bash
# Beta (id histórico, por defecto)
make build

# Producción (app id distinto en Connect IQ Store)
make build VARIANT=prod
```

La lista de productos está en `manifest.template.xml`. `minSdkVersion` es `3.1.0` (AnimationLayer). El ícono base es `scripts/assets/turnosweb-icon.png` (logo de Turnos Web); `make icons` lo escala para cada dispositivo. Animaciones: `make animations` (requiere los device packs instalados en el SDK Manager).

Equivalente manual (tras generar el manifest):

```bash
monkeyc -f monkey.jungle -o TurnosWeb.prg -y private_key.der -d fenix7s -w
```

## Regenerar animación de carga

El loading usa `WatchUi.AnimationLayer` con un GIF fuente convertido a Monkey Motion. No edites los `.mm` a mano: se generan desde `resources-anim/animations/loading-spinner.gif`. En `fr55` no hay animación: solo texto centrado.

```bash
make animations
```

Esto actualiza `resources-anim/animations/loading-spinner.mmm` y los `.mm` correspondientes a `COMMON_DEVICES` en `Makefile`. `resources-anim/` se incluye vía `monkey.jungle` (excepto `fr55`).

Empaquetado para la tienda Connect IQ:

```bash
make release              # → TurnosWeb-beta.iq
make release VARIANT=prod # → TurnosWeb-prod.iq
```

## Simulador

1. Arranca el simulador (en una terminal aparte):

   ```bash
   make simulator
   ```

2. Con el simulador en marcha, construye y carga la app:

   ```bash
   make run
   ```

`make run` compila y ejecuta `monkeydo` pasando el archivo **`*-settings.json`** al almacenamiento virtual del simulador; en **Linux** evita el error *«No settings file found for this app»* al editar ajustes desde el menú del simulador.

En el simulador, configura **dominio**, **usuario** y **contraseña** en **Archivo → Editar almacenamiento persistente → Editar datos de Application.properties**.

**Nota:** En reloj real las peticiones HTTPS suelen salir vía **Garmin Connect Mobile**; en el simulador el tráfico sale desde el equipo anfitrión.

## Configurar la cuenta

En el reloj, abre el menú de configuración:

- **Buscar gimnasio** — escribe el nombre o subdominio; la app consulta `getempresas` y muestra los resultados con nombre y localidad. Al elegir uno se guarda el subdominio correcto.
- **Dominio** — también puedes escribir el subdominio exacto (`mi-gimnasio`) o pegar una URL (`https://mi-gimnasio.turnosweb.com`); se normaliza automáticamente.
- **Usuario** y **Contraseña** — con el `TextPicker` nativo.
- **Modo de API** — `Auto`, `Nueva`, `Vieja` o `Móvil` (ver arriba).

También puedes configurar todo desde el móvil. Para introducir **dominio**, **usuario**, **contraseña** y **modo de API** en el reloj, hazlo desde la app **Garmin Connect IQ** en el teléfono:

1. Abre **Garmin Connect IQ**.
2. Pulsa **More** (más / menú, según versión).
3. **Garmin Devices** → elige tu **reloj**.
4. Entra en **Activities & Applications**.
5. Busca **Turnos Web** en la lista y abre sus **ajustes**.

Los nombres exactos de los menús pueden variar según idioma o versión de Garmin Connect IQ.

## Instalar en el reloj

1. Empareja el reloj con **Garmin Connect** y mantén el Bluetooth activo.
2. Genera `TurnosWeb.prg` firmado con tu clave.
3. Instala la app (extensión Connect IQ para VS Code, herramientas del SDK o publicación en la tienda Connect IQ).
4. Configura la cuenta en el móvil y sincroniza para que los ajustes lleguen al reloj.
5. Abre **Turnos Web** desde el menú de aplicaciones del reloj.

## Aviso legal (no oficial)

- Esta aplicación es un **proyecto independiente** desarrollado por terceros. **No tiene relación, atribución ni vínculo alguno** con Turnos Web, su empresa titular ni con ninguna de sus filiales o representantes.
- **No es una aplicación oficial** de Turnos Web ni de Garmin.
- **Garmin**, **Connect IQ**, **Garmin Connect** y los nombres o logotipos relacionados son **marcas comerciales** de Garmin Ltd. o de sus filiales. Esta app **no está respaldada, patrocinada ni aprobada** por Garmin.
- **Turnos Web**, **Turnos Web Lite** y los servicios o marcas asociados pertenecen a sus respectivos titulares. Esta app **no está respaldada, patrocinada ni aprobada** por Turnos Web.
- El software se ofrece **«tal cual»**, **sin garantía** de ningún tipo (incluidos el funcionamiento ininterrumpido, la exactitud de los datos o la compatibilidad con todos los dispositivos o versiones del sistema). **El uso es bajo tu propia responsabilidad.**
- El autor o los colaboradores del repositorio **no asumen responsabilidad** por daños directos o indirectos, pérdida de datos, incumplimiento de servicios de terceros o conflictos con las condiciones de uso de Garmin, Turnos Web u otros proveedores.
- Al usar la app debes cumplir las **condiciones de uso** y la **legislación aplicable** (incluidas las de Garmin Connect IQ, la tienda Connect IQ si publicas allí, y las del servicio Turnos Web / API que utilices).

## Licencia

Este repositorio es software de terceros pensado para integrarse con APIs y ecosistemas de Garmin y Turnos Web. Respeta las licencias del **SDK Connect IQ** de Garmin y las condiciones de uso de los servicios que emplees para compilar o distribuir la aplicación.
