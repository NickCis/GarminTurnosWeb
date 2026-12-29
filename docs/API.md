# API de Turnos Web

Referencia de los servicios usados por la app Connect IQ. Hay **tres generaciones** de API conviviendo:

| Generación | Endpoints principales | Uso en la app |
|---|---|---|
| **Nueva** (`training`) | `/v2/training`, `/v2/training/plan`, `/v2/training/entrenamiento` | Preferida por defecto |
| **Vieja web** (`entrenamiento`) | `/v2/home`, `/v2/entrenamiento/listado`, `/v2/entrenamiento/detalle` | Respaldo automático |
| **Móvil** (`pwa3`) | `/pwa/login`, `/pwa2/panelmensajes`, `/pwa3/listtraining`, `/pwa3/getplani` | Solo compatibilidad |

> **Seguridad:** las capturas HAR pueden contener email, contraseña, token y datos personales. No las subas al repositorio. La app nunca debe registrar `password`, `app1`, `app2`, `token` ni la cabecera `Authorization`.

---

## 1. Convenciones generales

### 1.1 Hosts

| Host | Uso |
|---|---|
| `https://global.turnosweb.com` | Búsqueda pública de gimnasios (`getempresas`) |
| `https://<subdominio>.turnosweb.com` | API del gimnasio (autenticación, home, entrenamientos) |
| `https://app.turnosweb.com` | Aplicación web (no la usa el reloj) |

`<subdominio>` es el `baseurl` del gimnasio, por ejemplo `mi-gimnasio` para `https://mi-gimnasio.turnosweb.com`.

### 1.2 Formato

- Todas las respuestas son JSON (`Content-Type: application/json`).
- La API v2 devuelve un sobre común:

```json
{
  "ok": true,
  "data": { }
}
```

- En errores de negocio puede venir:

```json
{
  "ok": false,
  "error": "Mensaje para el usuario",
  "code": "auth"
}
```

  Algunos endpoints heredados usan `err` en lugar de `error`. La app acepta ambos.
- Los campos pueden ser `null`; hay que tolerarlo.
- Las fechas usan `YYYY-MM-DD` (por ejemplo `2026-11-17`).
- Los identificadores suelen ser números en el JSON y se normalizan a texto en la app.

### 1.3 Autenticación

La API v2 usa **token Bearer**:

```http
Accept: application/json
Authorization: Bearer <token>
```

Los endpoints que devuelven datos del socio requieren token. `auth/login` y `auth/empresa` son públicos. La API móvil vieja usa `app1`/`app2` en el cuerpo de cada petición.

### 1.4 Query string

Los endpoints v2 reciben el gimnasio por query:

```
?subdomain=<subdominio>
```

Los valores deben ir URL-encoded (`Communications.encodeURL` en Monkey C).

---

## 2. Descubrimiento del gimnasio

### 2.1 `GET https://global.turnosweb.com/qr4fit/getempresas`

Busca gimnasios por subdominio exacto o por texto. No requiere autenticación.

**Parámetros:**

| Parámetro | Descripción |
|---|---|
| `sd` | Subdominio exacto, por ejemplo `sd=mi-gimnasio` |
| `q` | Texto de búsqueda por nombre, por ejemplo `q=adrogue` |
| `d` | Vacío. La app web lo envía junto con `q` (`&d=`) |

Se puede usar `sd` o `q`, no ambos.

**Respuesta:**

```json
{
  "e": {
    "0": {
      "id": "846",
      "etoken": "846",
      "nombre": "Mi Gimnasio",
      "direccion": "Calle 123",
      "localidad": "Localidad",
      "provincia": "Buenos Aires",
      "lat": "-34.8000000",
      "lng": "-58.4000000",
      "pais": "Argentina",
      "baseurl": "mi-gimnasio"
    }
  }
}
```

**Campos relevantes:**

| Campo | Tipo | Descripción |
|---|---|---|
| `e` | Objeto o array | Resultados. La app web lo recibe como objeto con claves `"0"`, `"1"`, …; conviene aceptar también array |
| `id` / `etoken` | Texto numérico | Identificador interno de la empresa |
| `nombre` | Texto | Nombre comercial |
| `direccion`, `localidad`, `provincia`, `pais` | Texto | Ubicación |
| `baseurl` | Texto | Subdominio a usar en `https://<baseurl>.turnosweb.com` |

**Algoritmo recomendado (igual al de la app web):**

1. Normalizar la entrada a minúsculas, quitando `https://`, rutas y `.turnosweb.com`.
2. Pedir `getempresas?sd=<entrada>`.
3. Si algún resultado tiene `baseurl` igual a la entrada, usarlo.
4. Si no, pedir `getempresas?q=<texto>&d=`.
5. Si no hay resultados y la entrada parece un subdominio, validarlo con `GET https://<entrada>.turnosweb.com/v2/auth/empresa?subdomain=<entrada>` (sección 2.2) y usar `data.subdomain`/`data.nombre`.
6. Mostrar hasta ~15 resultados con `nombre` y `localidad · provincia`.
7. Al elegir, guardar `baseurl` como dominio.

### 2.2 `GET https://<subdominio>.turnosweb.com/v2/auth/empresa`

Valida un subdominio y devuelve los datos públicos del gimnasio. No requiere token.

**Query:** `?subdomain=<subdominio>`

**Respuesta:**

```json
{
  "ok": true,
  "data": {
    "id": 846,
    "subdomain": "mi-gimnasio",
    "nombre": "Mi Gimnasio",
    "sede_id": 0,
    "multisede": 0,
    "sedes": [],
    "pais": 1,
    "moneda": "$",
    "huso": 0,
    "logo": "https://static.turnosweb.com/d/mi-gimnasio/logo.webp",
    "registro_habilitado": true,
    "impago": 0,
    "extra": 0,
    "modulos": {
      "entrenamiento": 1,
      "training": 1
    }
  }
}
```

`data.modulos.training` y `data.modulos.entrenamiento` indican qué generación de entrenamientos está habilitada. La app puede usarlos como pista, pero el fallback real se decide por la respuesta de cada endpoint.

---

## 3. Autenticación API v2

### 3.1 `POST https://<subdominio>.turnosweb.com/v2/auth/login`

**Cuerpo:**

```json
{
  "subdomain": "mi-gimnasio",
  "username": "usuario@example.com",
  "password": "********"
}
```

**Respuesta:**

```json
{
  "ok": true,
  "data": {
    "token": "<token>",
    "usuario": {
      "id": 123456,
      "nombre": "Nombre Apellido",
      "username": "usuario@example.com",
      "role": 0,
      "avatar": "https://img.turnosweb.com/a/846/123456.jpg?0",
      "perfil_completo": true,
      "dni": "00000000",
      "saldo": 0,
      "nivel": 0,
      "medico_venc": "2026-01-01"
    },
    "empresa": {
      "id": 846,
      "subdomain": "mi-gimnasio",
      "nombre": "Mi Gimnasio",
      "modulos": {
        "entrenamiento": 1,
        "training": 1
      }
    }
  }
}
```

**Campos de sesión:**

| Campo | Uso |
|---|---|
| `data.token` | Token Bearer para el resto de peticiones v2 |
| `data.usuario` | Datos del socio (nombre, id, etc.) |
| `data.empresa` | Datos del gimnasio |

El token es un valor opaco con forma de JWT. No debe interpretarse en el reloj; solo guardarse y enviarse. Puede expirar.

### 3.2 `GET https://<subdominio>.turnosweb.com/v2/auth/refresh`

Renueva el token usando el token actual.

**Headers:** `Authorization: Bearer <token>`

**Query:** `?subdomain=<subdominio>`

**Respuesta:** mismo formato que `auth/login` (`token`, `usuario`, `empresa`).

Si responde `401/403` o `{"ok":false,"code":"auth"}`, la sesión ya no es válida y hay que volver a hacer login.

---

## 4. API nueva: `training`

### 4.1 `GET /v2/training`

Resumen del socio: planes asignados, semana actual, entrenamientos de hoy, marcas y estado de acceso.

**Query:** `?subdomain=<subdominio>`

**Respuesta (ejemplo resumido):**

```json
{
  "ok": true,
  "data": {
    "hoy": {
      "fecha": "2026-11-17",
      "wods": [],
      "entrenamientos": []
    },
    "asignaciones": [
      {
        "id": 13,
        "tipo": "musculacion",
        "grupal": false,
        "agenda": null,
        "grupo": null,
        "origen": "profesor",
        "plan_id": 8,
        "plan": "Potencia Hombre",
        "semanas": 4,
        "entrenamiento_id": null,
        "entrenamiento": null,
        "formato": null,
        "fecha_inicio": "2026-11-11",
        "fecha_fin": "2026-12-11",
        "notas": null
      }
    ],
    "planes": [
      {
        "asignacion_id": 13,
        "plan": "Potencia Hombre",
        "semana": 2,
        "semanas": 4,
        "dias": [
          {
            "dia": 1,
            "letra": "L",
            "toca": 1,
            "hecho": 0,
            "entrenamiento_id": 66,
            "entrenamiento": "Potencia hombre 1",
            "hoy": false
          }
        ],
        "sesiones_semana": 3,
        "hechas_semana": 0,
        "hechas_total": 0
      }
    ],
    "proximos_wods": [],
    "marcas": [],
    "tiene_algo": true,
    "acceso": {
      "secciones": {
        "crossfit": { "activa": false, "acceso": false },
        "musculacion": { "activa": true, "acceso": true }
      },
      "al_dia": true,
      "bloqueado": false,
      "motivo": null,
      "accion": null,
      "eleccion": false
    }
  }
}
```

**Campos principales:**

| Campo | Descripción |
|---|---|
| `data.asignaciones` | Planes o entrenamientos asignados al socio. Es la fuente principal para la lista de “workouts” |
| `data.planes` | Resumen de la semana actual por asignación |
| `data.hoy` | WODs/entrenamientos del día |
| `data.acceso` | Estado de acceso. Si `bloqueado` es `true`, mostrar `motivo` |
| `data.tiene_algo` | Indica si hay algo para mostrar |

**Asignación:**

| Campo | Descripción |
|---|---|
| `id` | `asignacion_id` |
| `plan_id` / `plan` | Plan asignado (si es un plan) |
| `entrenamiento_id` / `entrenamiento` | Entrenamiento suelto (si no es plan) |
| `tipo` | `musculacion`, `crossfit`, etc. |
| `origen` | `profesor`, `socio`, etc. |
| `semanas`, `fecha_inicio`, `fecha_fin` | Vigencia |
| `notas` | Notas del profesor |

### 4.2 `GET /v2/training/plan`

Detalle de un plan: semanas, días y entrenamientos de cada día.

**Query:**

| Parámetro | Descripción |
|---|---|
| `subdomain` | Subdominio |
| `asignacion_id` | Id de la asignación (recomendado) |
| `id` | Id del plan, si no hay asignación |

La app web envía `asignacion_id` cuando existe; si no, `id`.

**Respuesta (ejemplo resumido):**

```json
{
  "ok": true,
  "data": {
    "plan": {
      "id": 8,
      "tipo": "musculacion",
      "nombre": "Potencia Hombre",
      "descripcion": null,
      "objetivo": null,
      "dificultad": null,
      "semanas": 4
    },
    "asignacion": {
      "id": 13,
      "tipo": "musculacion",
      "plan_id": 8,
      "plan": "Potencia Hombre",
      "semanas": 4,
      "fecha_inicio": "2026-11-11",
      "fecha_fin": "2026-12-11"
    },
    "semana_actual": 2,
    "dia_actual": 2,
    "fecha_inicio": "2026-11-11",
    "semanas": [
      {
        "semana": 1,
        "dias": [
          {
            "dia": 1,
            "nombre": "Lunes",
            "entrenamientos": [
              {
                "entrenamiento_id": 66,
                "nombre": "Potencia hombre 1",
                "formato": null,
                "duracion_min": null,
                "ejercicios": 6,
                "notas": null
              }
            ]
          }
        ]
      }
    ],
    "hechos": []
  }
}
```

**Campos:**

| Campo | Descripción |
|---|---|
| `plan` | Datos del plan |
| `asignacion` | Datos de la asignación |
| `semana_actual`, `dia_actual` | Posición actual dentro del plan |
| `semanas[]` | Semanas del plan |
| `semanas[].semana` | Número de semana |
| `semanas[].dias[]` | Días con entrenamiento |
| `semanas[].dias[].dia` | Número de día (1 = lunes) |
| `semanas[].dias[].nombre` | Nombre del día (`Lunes`, …) |
| `semanas[].dias[].entrenamientos[]` | Sesiones de ese día |
| `...entrenamiento_id` | Id para pedir el detalle |
| `...nombre` | Nombre de la sesión |
| `...formato`, `...duracion_min`, `...ejercicios`, `...notas` | Metadatos |
| `hechos` | Sesiones ya realizadas (si el servidor las devuelve) |

Un mismo día puede tener más de un entrenamiento. La app debe mostrar una entrada por cada `entrenamiento_id`.

### 4.3 `GET /v2/training/entrenamiento`

Detalle de una sesión.

**Query:**

| Parámetro | Descripción |
|---|---|
| `subdomain` | Subdominio |
| `id` | `entrenamiento_id` |
| `asignacion_id` | Opcional; contextualiza el plan |

**Respuesta (ejemplo resumido):**

```json
{
  "ok": true,
  "data": {
    "entrenamiento": {
      "id": 66,
      "tipo": "musculacion",
      "tipo_nombre": "Sala de musculación",
      "nombre": "Potencia hombre 1",
      "descripcion": null,
      "descripcion_html": null,
      "objetivo": null,
      "dificultad": null,
      "duracion_min": null,
      "formato": null,
      "time_cap_min": null,
      "rondas": null,
      "bloques": [
        {
          "clave": "principal",
          "nombre": "Ejercicios",
          "items": [
            {
              "id": 128,
              "nombre": "dominada",
              "z_exercise_id": null,
              "movimiento_id": null,
              "video": null,
              "categoria": null,
              "musculos": null,
              "series": "4",
              "repeticiones": "6",
              "carga": null,
              "descanso": null,
              "tempo": null,
              "distancia": null,
              "duracion": null,
              "notas": null
            }
          ]
        }
      ],
      "ejercicios": 6,
      "videos": []
    },
    "asignacion_id": 13,
    "mis_resultados": []
  }
}
```

**Campos del entrenamiento:**

| Campo | Descripción |
|---|---|
| `nombre` | Título |
| `tipo`, `tipo_nombre` | Tipo de sesión |
| `descripcion` | Descripción en texto plano |
| `descripcion_html` | Descripción en HTML (si existe, tiene prioridad) |
| `objetivo`, `dificultad`, `duracion_min`, `formato` | Metadatos |
| `time_cap_min`, `rondas` | Metadatos de CrossFit |
| `bloques[]` | Bloques de ejercicios |
| `videos[]` | Videos |
| `ejercicios` | Cantidad de ejercicios |

**Bloque:**

| Campo | Descripción |
|---|---|
| `clave` | Identificador interno |
| `nombre` | Nombre visible (`Ejercicios`, `Calentamiento`, …) |
| `items[]` | Ejercicios |

**Item de ejercicio:**

| Campo | Descripción |
|---|---|
| `nombre` | Nombre del ejercicio |
| `series`, `repeticiones` | Series y repeticiones (texto) |
| `carga`, `descanso`, `tempo` | Parámetros opcionales |
| `distancia`, `duracion` | Para trabajos por distancia/tiempo |
| `notas` | Notas |
| `video` | Video opcional |

**Render recomendado en el reloj:**

1. Si `descripcion_html` no está vacío, limpiar HTML y usarlo como cuerpo.
2. Si no, usar `descripcion`.
3. Agregar una línea de metadatos, si hay (`formato`, `time_cap_min`, `rondas`, `duracion_min`).
4. Por cada bloque, agregar su `nombre` (excepto `Ejercicios`) y por cada item:
   `series`x`repeticiones` + `nombre` + extras (`carga`, `descanso`, `tempo`, `notas`).
5. Si no hay bloques ni descripción, mostrar “Sin detalle”.

### 4.4 `POST /v2/training/resultado`

Guarda un resultado del usuario. Es lo que usa "Marcar como hecho". Requiere `Authorization: Bearer <token>`.

**Body (JSON):**

```json
{
  "subdomain": "<subdominio>",
  "entrenamiento_id": 51,
  "asignacion_id": 135,
  "resultado": "Hecho",
  "rx": 0,
  "escala": "",
  "comentario": ""
}
```

**Respuesta:**

```json
{
  "ok": true,
  "data": {
    "resultado": {
      "id": 122,
      "fecha": "2026-12-29",
      "resultado": "Hecho",
      "rx": false,
      "escala": null,
      "comentario": null,
      "origen": "cliente"
    }
  }
}
```

- No se envía fecha: el servidor la asigna.
- Después del POST, `training/entrenamiento` devuelve ese resultado en `data.mis_resultados[]`. La app no lo muestra.
- `training/plan` incluye `data.hechos[]` (`entrenamiento_id`, `fecha`), que la web usa para contar los hechos de la semana.

### 4.5 Endpoints nuevos relacionados (no usados por esta app)

La app web también expone, entre otros:

| Endpoint | Uso |
|---|---|
| `GET /v2/training/wod` | Detalle de un WOD |
| `GET /v2/training/catalogo` | Catálogo de planes/entrenamientos |
| `GET /v2/training/ejercicios`, `/movimiento` | Ejercicios y movimientos |
| `GET /v2/training/marcas`, `/marca` | Marcas |
| `POST /v2/training/borrarresultado` | Borra un resultado (`id`) |
| `GET /v2/training/ranking` | Ranking |
| `GET /v2/entrenamiento/benchmark(s)`, `/leaderboard`, `/scores`, `/registro` | Benchmarks y scores |

No son necesarios para listar y ver entrenamientos.

---

## 5. API vieja web: `entrenamiento`

Se usa como respaldo cuando `training` no está disponible o no devuelve datos.

### 5.1 `GET /v2/home`

Datos del socio y **programas** (la lista de “workouts” de la API vieja).

**Query:** `?subdomain=<subdominio>`

**Respuesta (resumida):**

```json
{
  "ok": true,
  "data": {
    "empresa": { "id": 846, "nombre": "Mi Gimnasio" },
    "usuario": { "id": 123456, "nombre": "Nombre Apellido" },
    "programas": [
      { "id": 480, "nombre": "Nombre del programa", "bg": 6 }
    ],
    "hoy": [],
    "proximo": null,
    "creditos": null,
    "abonos": [],
    "publicaciones": [],
    "beneficios": [],
    "pendientes": { "mensajes": 0, "publicaciones": 0 },
    "terminos": null,
    "certificado": {},
    "encuesta": null
  }
}
```

| Campo | Uso |
|---|---|
| `programas[]` | Lista de programas del socio |
| `programas[].id` | `tipo` para `entrenamiento/listado` |
| `programas[].nombre` | Nombre visible |
| `programas[].bg` | Fondo/imagen (no usado en el reloj) |

### 5.2 `GET /v2/entrenamiento/listado`

Lista los WODs/entrenamientos de un programa.

**Query:**

| Parámetro | Descripción |
|---|---|
| `subdomain` | Subdominio |
| `tipo` | `programas[].id` |

**Respuesta:**

```json
{
  "ok": true,
  "data": {
    "wods": [
      {
        "contenido": null,
        "id": 71162,
        "tipo": 480,
        "tipo_nombre": "Nombre del programa",
        "programa_id": 0,
        "programa": null,
        "titulo": "DIA 2",
        "fecha": "2026-11-03",
        "unidad": 0,
        "plani_id": 0,
        "bloqueado": false,
        "cantidad": 1
      }
    ]
  }
}
```

| Campo | Uso |
|---|---|
| `wods[].id` | Id para pedir el detalle |
| `wods[].titulo` | Título |
| `wods[].fecha` | Fecha (`YYYY-MM-DD`) |
| `wods[].tipo` | Programa |
| `wods[].bloqueado` | Si está bloqueado |

### 5.3 `GET /v2/entrenamiento/detalle`

Detalle de un WOD.

**Query:**

| Parámetro | Descripción |
|---|---|
| `subdomain` | Subdominio |
| `id` | `wods[].id` del listado |

**Respuesta:**

```json
{
  "ok": true,
  "data": {
    "wods": [
      {
        "id": 71162,
        "tipo": 480,
        "tipo_nombre": "Nombre del programa",
        "programa_id": 0,
        "programa": null,
        "titulo": "DIA 2",
        "contenido": "<p>4x7 pecho (potencia)</p><p>4x10 apertura</p>",
        "fecha": "2026-11-03",
        "unidad": 0,
        "plani_id": 0,
        "bloqueado": false,
        "cantidad": 1,
        "videos": [],
        "ejercicios": []
      }
    ]
  }
}
```

`contenido` es HTML (a veces con etiquetas de Word/Office). Hay que limpiarlo antes de mostrarlo. Los `videos[]` y `ejercicios[]` pueden venir vacíos.

---

## 6. API móvil (compatibilidad)

Solo se usa si el gimnasio no tiene ninguna de las APIs v2. Reproduce el comportamiento de la app móvil anterior.

### 6.1 `POST /pwa/login`

**Headers:** `X-Requested-With: com.turnosweb.lite`

**Cuerpo:**

```json
{
  "username": "usuario@example.com",
  "password": "********",
  "en": 0
}
```

**Respuesta:**

```json
{
  "ok": true,
  "err": "",
  "ck": { "0": "123456", "1": "<app2>" },
  "user": { }
}
```

Guardar `ck["0"]` como `app1` (numérico) y `ck["1"]` como `app2` (texto).

### 6.2 `POST /pwa2/panelmensajes`

**Cuerpo:**

```json
{
  "app1": 123456,
  "app2": "<app2>",
  "cookieios": "",
  "en": 0
}
```

**Respuesta:** array `w` con los workouts:

```json
{
  "w": [
    { "id": "480", "detalle": "Nombre del programa", "bg": "6" }
  ]
}
```

### 6.3 `POST /pwa3/listtraining`

**Cuerpo:**

```json
{
  "id": "<workout_id>",
  "app1": 123456,
  "app2": "<app2>",
  "cookieios": "",
  "en": 0
}
```

**Respuesta:** array `l`:

```json
{
  "l": [
    {
      "id": "<training_id>",
      "titulo": "Dia 1",
      "detalle": "Nombre del programa",
      "wod": "2026-11-03",
      "tipo_wod": "<workout_id>"
    }
  ]
}
```

### 6.4 `POST /pwa3/getplani`

**Cuerpo:**

```json
{
  "id": "<training_id>",
  "wod": "2026-11-03",
  "tipo_wod": "<workout_id>",
  "tipo": 1,
  "app1": 123456,
  "app2": "<app2>",
  "cookieios": "",
  "en": 0
}
```

**Respuesta:** array `l`; el elemento correspondiente tiene `titulo` y `detalle` (HTML).

---

## 7. Errores y estados

### 7.1 HTTP

| Código | Significado | Acción de la app |
|---|---|---|
| `200` | OK | Procesar `ok`/`data` |
| `400` | Petición inválida / credenciales | Mostrar mensaje del servidor |
| `401`, `403` | No autenticado / token vencido | Intentar `auth/refresh`; si falla, pedir login |
| `404` | Endpoint o recurso no disponible | En modo Auto, pasar a la siguiente API |
| `5xx` | Error del servidor del gimnasio | Mostrar error; usar caché si existe |

### 7.2 Códigos de `Communications` en Connect IQ

`makeWebRequest` puede devolver códigos negativos:

| Código | Significado |
|---|---|
| `NETWORK_REQUEST_TIMED_OUT` | Timeout |
| `NETWORK_RESPONSE_TOO_LARGE` | Respuesta demasiado grande |
| `INVALID_HTTP_BODY_IN_NETWORK_RESPONSE` | JSON inválido |
| `INVALID_HTTP_HEADER_FIELDS_IN_NETWORK_RESPONSE` | Headers inválidos |
| Otros negativos | Error de red / sin conexión |

La app distingue además si el reloj está conectado al celular:

- `System.getDeviceSettings().phoneConnected == false` → **“Conectá el reloj al celular”**.
- Conectado pero sin respuesta → **error de red**.

### 7.3 Mapeo interno de errores

La app clasifica cada respuesta en:

| `kind` | Origen | UI |
|---|---|---|
| `ok` | HTTP 200 y `ok != false` | Datos |
| `auth` | 401/403 o `code: "auth"` | “Sesión vencida” / login |
| `no_phone` | Código negativo y reloj desconectado | “Conectá el reloj al celular” |
| `network` | Código negativo | “Error de red” |
| `not_found` | 404 | “Función no disponible” |
| `server` | 5xx | “Error del servidor del gimnasio” |
| `api` | `ok: false` con `error`/`err` | Mensaje del servidor |
| `parse` | Respuesta no JSON / sin forma esperada | “Respuesta inválida” |

### 7.4 Errores de login

Mostrar siempre un mensaje explícito:

- Credenciales incorrectas → `Usuario o contraseña incorrectos`.
- Token vencido → `Sesión vencida. Iniciá sesión de nuevo.`
- Sin conexión al celular → `Conectá el reloj al celular`.
- Gimnasio/subdominio inexistente → `Esta función no está disponible para este gimnasio`.
- Error del servidor → `Error del servidor del gimnasio (500)`.

Nunca mostrar solo “Error” o una pantalla vacía.

---

## 8. Estrategia de la app

### 8.1 Modos de API

Configurable en **Garmin Connect IQ → Ajustes** y en el **menú del reloj**:

| Modo | Comportamiento |
|---|---|
| `Auto` (por defecto) | Intenta `training`; si no hay datos/está disponible, prueba `entrenamiento`; por último `pwa3` |
| `Nueva` | Solo `training` |
| `Vieja` | Solo `entrenamiento` (web) |
| `Móvil` | Solo `pwa3` (compatibilidad) |

**Fallback en Auto:**

1. `GET /v2/training` → asignaciones/planes.
2. Si falla con 404/red/servidor/parse o vuelve vacío → `GET /v2/home` → programas.
3. Si también falla/vacío → `POST /pwa2/panelmensajes` (haciendo login móvil si hace falta).
4. Si todas fallan, mostrar el último error; si alguna respondió vacía, mostrar “Sin entrenamientos”.

Un error de autenticación (`auth`) **no** dispara fallback: se muestra el error de sesión.

### 8.2 Sesión

- API v2: guardar `token` en `Storage`; usarlo en `Authorization`.
- Ante `401/403` o `code: "auth"`: llamar una vez a `auth/refresh`.
- Si el refresh falla: borrar token y mostrar “Sesión vencida”.
- API móvil: guardar `app1`/`app2` y usarlos en cada POST.
- El menú **Iniciar sesión** permite reautenticar sin borrar dominio/usuario/contraseña.

### 8.3 Caché

Estrategia **cache-first / stale-while-revalidate**:

1. Al abrir una pantalla, mostrar de inmediato los datos guardados (si existen).
2. Lanzar la petición de red en segundo plano con un banner “Actualizando…”.
3. Si la red responde, guardar y reemplazar los datos.
4. Si falla y hay caché, mantener los datos y mostrar un banner:
   - `Offline` (sin internet o sin celular)
   - `No se pudo actualizar · datos guardados`
   - `Sesión vencida · datos guardados`
5. Si falla y no hay caché, mostrar el error bloqueante.
6. Si falla el guardado en caché (almacenamiento lleno), mostrar `No se pudo guardar la caché` sin perder los datos en pantalla.
7. Si no hay sesión válida pero hay caché, abrir igualmente la app en modo **solo caché** y mostrar `Sesión vencida · datos guardados`; el menú permite iniciar sesión de nuevo.
8. Si no hay sesión ni caché, abrir la pantalla de configuración.

Las claves de caché se separan por modo (`auto`, `training`, `entrenamiento`, `mobile`) para no mezclar formatos. Al cambiar dominio, credenciales o modo se limpia la caché y la sesión.

### 8.4 Normalización para la UI

| Nivel | API nueva (`training`) | API vieja web (`entrenamiento`) | API móvil |
|---|---|---|---|
| Lista 1 | `asignaciones[]` (plan o entrenamiento) | `home.programas[]` | `panelmensajes.w[]` |
| Lista 2 | `training/plan.semanas[].dias[].entrenamientos[]` | `entrenamiento/listado.wods[]` | `listtraining.l[]` |
| Detalle | `training/entrenamiento.entrenamiento` | `entrenamiento/detalle.wods[0]` | `getplani.l[]` |

La app guarda en cada elemento un campo `kind` (`v2`, `ent`, `mobile`) para saber qué endpoint usar al pedir el siguiente nivel.

### 8.5 Pantallas

- **Lista 1:** planes/programas. En la API nueva, si hay una sola asignación se puede entrar directo; si hay varias, mostrar la lista.
- **Lista 2 (API nueva):** menú de semanas (`Semana 1`, `Semana 2`, …) con la cantidad de sesiones. Al entrar a una semana se muestran sus sesiones.
- **Lista 2 (API vieja/móvil):** sesiones/WODs directamente, sin menú de semanas.
- **Detalle:** título + cuerpo de texto limpio, con scroll.

La configuración inicial es una misma vista con dos páginas: una explicación de pantalla completa con la ruta de Connect IQ y un indicador curvo de la acción Start, y la lista de opciones al bajar. La lista tiene **Buscar gimnasio** primero (autocompleta el dominio), luego dominio, usuario, contraseña, modo de API y **Continuar**. Continuar se muestra en gris con subtítulo rojo cuando falta un dato. La búsqueda de gimnasio muestra una pantalla de carga y un menú de error con opción **Reintentar** ante fallas de red o respuestas inválidas.

---

## 9. Privacidad y datos sensibles

- No commitear archivos HAR, logs ni capturas con `Authorization`, `token`, `app1`, `app2`, `password`, email o DNI.
- La app redacta estos valores en los logs de depuración (`HttpDebug`).
- El token y las credenciales se guardan en el almacenamiento privado de la app Connect IQ.
- Al cerrar sesión se borran credenciales, token, `app1`/`app2` y toda la caché.
- La documentación y los ejemplos usan datos ficticios.
