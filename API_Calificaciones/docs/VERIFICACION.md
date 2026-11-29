# Verificación local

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

Pendiente: construir la imagen Docker en el proveedor (Docker no está instalado localmente), comprobar HTTPS público, hacer una prueba desde un iPhone y verificar disponibilidad del hosting tras inactividad. El cliente Swift es un ejemplo preparado en Windows, sin compilación en Xcode en esta máquina.
