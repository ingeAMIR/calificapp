# Contrato REST v1

Base local: `http://localhost:8081/API_Calificaciones/api`.
Base pública: `https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api`.

Todas las rutas salvo `GET /salud` y `POST /auth/login` requieren `Authorization: Bearer TOKEN`. Los cuerpos usan `Content-Type: application/json`. No existe registro público de usuarios ni se aceptan roles del cliente para autorizar operaciones.

## Autenticación

```http
POST /auth/login
Content-Type: application/json

{"email":"mate@demo.escuela","password":"CLAVE_DEL_ARCHIVO_LOCAL"}
```

Respuesta 200:

```json
{"token":"TOKEN_ALEATORIO","tipo":"Bearer","expira_en":"2026-11-29T12:00:00Z","usuario":{"id":2,"nombre":"Profesor de Matemáticas","email":"mate@demo.escuela","rol":"PROFESOR"}}
```

- `GET /auth/me`: perfil del usuario autenticado.
- `POST /auth/logout`: revoca el token actual; responde 204 sin cuerpo.
- `PUT /auth/password`: `{"actual":"CLAVE_ACTUAL","nueva":"CLAVE_NUEVA_DE_12_A_128_CARACTERES"}`. Revoca todas sus sesiones: volver a login.
- `GET /salud`: 200 con `estado=ok` y `base_de_datos=MySQL`; 503 si no puede consultar la base/esquema.

## Catálogos

Para cada recurso de la tabla:

| Método | Ruta | Resultado |
| --- | --- | --- |
| GET | `/{recurso}?limit=100&offset=0` | Lista paginada y total |
| GET | `/{recurso}/{id}` | Registro individual |
| POST | `/{recurso}` | Crear (201), solo coordinador |
| PUT | `/{recurso}/{id}` | Actualizar campos enviados (200), solo coordinador |
| DELETE | `/{recurso}/{id}` | Baja lógica (204), solo coordinador |

| Recurso | Campos obligatorios para POST | Opcionales | Filtros |
| --- | --- | --- | --- |
| usuarios | nombre, email, password, rol (`COORDINADOR` o `PROFESOR`) | activo | rol, activo |
| ciclos | nombre, fecha_inicio, fecha_fin | activo | activo |
| grupos | ciclo_id, grado (1..3), nombre | activo | ciclo_id, activo |
| materias | nombre | activo | activo |
| alumnos | matricula, nombre, apellidos | activo | activo |
| inscripciones | alumno_id, grupo_id, ciclo_id | activo | alumno_id, grupo_id, ciclo_id, activo |
| asignaciones | profesor_id, grupo_id, materia_id | activo | profesor_id, grupo_id, materia_id, activo |
| periodos | ciclo_id, nombre, numero (1..3) | abierto, activo | ciclo_id, activo |

Los booleanos de cuerpo son `true`/`false` JSON. En query `activo` acepta también `1`/`0`. Fechas: `yyyy-MM-dd`. IDs son enteros positivos; calificaciones y IDs no se reciben como strings. Los campos desconocidos se rechazan para detectar errores del cliente. `PUT` acepta cambios parciales, pero nunca cambia las claves inmutables explicadas en README. `password` no se devuelve en ninguna respuesta.

Ejemplo de lista:

```json
{"datos":[{"id":1,"nombre":"Matemáticas","activo":true}],"total":1,"limit":100,"offset":0}
```

El servidor filtra automáticamente los datos de un profesor según sus asignaciones. El coordinador ve también bajas; para solo activos usa `?activo=true`. No envíes `profesor_id` para simular otra identidad. Los filtros solo reducen los resultados permitidos.

Para agregar un alumno durante el año: primero `POST /alumnos`, después `POST /inscripciones`. Para darlo de baja: `DELETE /alumnos/{id}`. Sus calificaciones permanecen disponibles al coordinador.

## Calificaciones

`GET /calificaciones` admite `alumno_id`, `inscripcion_id`, `asignacion_id`, `grupo_id`, `materia_id`, `periodo_id`, `ciclo_id`, `limit` (1..100) y `offset` (>=0).

`GET /calificaciones/{id}` devuelve un registro con nombres del alumno, materia, grupo, periodo, `version`, `actualizado_por` y `actualizado_en` UTC.

Crear, como profesor asignado o coordinador:

```http
POST /calificaciones
Authorization: Bearer TOKEN
Content-Type: application/json

{"inscripcion_id":1,"asignacion_id":1,"periodo_id":2,"valor":8.75,"observaciones":"Buen desempeño"}
```

Responde 201 con el registro completo y `version:1`. Existe una sola captura por inscripción/asignación/periodo; un duplicado responde 409. El periodo debe pertenecer al ciclo de la inscripción y ambos lados deben compartir grupo.

Modificar:

```http
PUT /calificaciones/31
Authorization: Bearer TOKEN
Content-Type: application/json

{"valor":9.25,"observaciones":"Corrección de evaluación","version":1}
```

Responde 200 y `version:2`. Conserva observaciones si no se envían. Para borrar observaciones usa `""`. Si otro dispositivo ya guardó, responde 409: vuelve a consultar el registro y muestra el conflicto al usuario. No reintentes automáticamente sobrescribiendo.

Eliminar: `DELETE /calificaciones/31?version=2`, solo coordinador. Responde 204. La auditoría conserva el registro previo. El profesor puede crear/editar, pero no eliminar capturas.

El coordinador cierra un trimestre con `PUT /periodos/{id} {"abierto":false}`; desde ese momento solo el coordinador puede corregir las capturas existentes o agregar faltantes de ese periodo. Un registro con `activo=false` no admite captura por ningún rol.

## Reportes del coordinador

- `GET /reportes/alumnos/{id}?ciclo_id=1`: alumno, inscripción, matriz de materias/periodos con faltantes `null` y promedios por materia.
- `GET /reportes/resumen`: cantidades de alumnos, profesores, grupos activos y calificaciones capturadas, considerando todos los ciclos.
- `GET /reportes/auditoria?limit=100&offset=0`: autor, acción, recurso, registro, valor anterior/nuevo y fecha. No se permite editar la auditoría mediante la API.

## Errores

```json
{"error":{"status":403,"mensaje":"Solo el coordinador puede realizar esta acción","referencia":"identificador-para-logs"}}
```

| HTTP | Acción de la app |
| --- | --- |
| 400 | Mostrar validación y corregir la entrada |
| 401 | Volver al login; token ausente, inválido o vencido |
| 403 | Acción no permitida o periodo cerrado |
| 404 | No existe o no es visible para ese profesor |
| 409 | Duplicado, relación inválida o conflicto de edición; recargar |
| 413 | Reducir el cuerpo JSON; límite de 16 KiB |
| 415 | Corregir `Content-Type` |
| 429 | Esperar cinco minutos tras demasiados intentos |
| 500/503 | Mostrar indisponibilidad y permitir reintento; no mostrar detalles internos |

Las listas pueden estar vacías sin ser un error. Los catálogos devuelven IDs de relaciones; carga los catálogos autorizados para resolver nombres. Las calificaciones ya incluyen nombres de visualización.
