# Verificación del backend

Preparación: 28–29 de noviembre de 2026, zona America/Mexico_City.

- JDK 21 de BellSoft; NetBeans 25/Ant; Tomcat 11.0.27; servidor MySQL 8.0.46 instalado en Windows.
- Compilación `package-local` y compilación estándar `dist` de NetBeans: correctas.
- Base de demostración `calificaciones`: independiente de BloodHealth, con usuario propio de base, claves aleatorias y datos ficticios.
- Base de pruebas `calificaciones_test`: separada de la demostración.
- **114 comprobaciones HTTP pasaron** ejecutando `tests/integration.py` contra Tomcat y MySQL reales. El detalle está en `.local/test-results.json`.
- Contrato OpenAPI 3.0.3 validado con `openapi-spec-validator`; 26 rutas documentadas.
- Respaldo MySQL local generado con `mysqldump` y almacenado fuera del repositorio.

Se comprobó login, tokens inválidos, logout, cambio de contraseña y revocación; roles y aislamiento por asignación; CRUD y bajas lógicas, incluso archivar inscripciones de alumnos ya dados de baja; unicidad de matrícula e inscripción; escala y precisión; cierre de periodos; pertenencia a grupo/ciclo; preservación del historial; auditoría; paginación; filtros maliciosos; JSON inválido/duplicado, tamaño y profundidad; bloqueo del último coordinador; límite de intentos; y dos escrituras concurrentes sobre la misma versión (200 y 409).

La revisión visual en NetBeans no se pudo realizar porque el componente de control de Windows devolvió `Computer Use native pipe is unavailable`. El proyecto conserva metadatos web Ant de NetBeans y su compilación estándar sí se ejecutó con éxito.

## Verificación pública en Northflank

El 29 de noviembre de 2026 se construyó y desplegó la imagen Docker en Northflank Sandbox, con API de 256 MB y MySQL 8.0.46 privado con TLS. El panel mostró `Running`, health check aprobado y cero reinicios inesperados.

Base pública: `https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api`.

**46 comprobaciones públicas correctas**: HTTPS y salud de MySQL; login de coordinador, Matemáticas y Español; roles; 15 alumnos, 2 materias, 3 grupos y 30 notas; aislamiento de materias/asignaciones; rechazo de bajas de alumnos y auditoría para profesores; creación y edición de una nota por Matemáticas; invisibilidad para Español; rechazo de eliminación por profesor; conflicto de versión; boleta; eliminación por coordinador; logout y revocación. La nota temporal se eliminó y permanecieron las 30 notas iniciales. El historial de auditoría de la prueba se conserva. Resultado sin tokens en `.local/northflank-verificacion.json`.

Pendiente del equipo iOS: compilar y probar el cliente Swift en Xcode y ejecutar el flujo completo desde un iPhone o simulador. La ausencia de suspensión por inactividad es una característica publicada del plan Sandbox, no una prueba de disponibilidad indefinida realizada por este proyecto.
