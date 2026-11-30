# API Calificaciones — secundaria

Backend REST en Java 21, Jersey 4, Gson, JDBC y **MySQL 8**, compatible con NetBeans 25 y Tomcat 11. Conserva la tecnología y las librerías del ejemplo `API_BloodHealth`, con un dominio escolar y permisos propios.

## API pública para el equipo

`https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api`

Desplegada en Northflank Sandbox gratuito con MySQL privado y TLS. Verificación pública: **46 comprobaciones correctas**, además de las 114 pruebas locales. `GET /salud` verifica también MySQL. Consulta `docs/PRESENTACION.md` para integrar y presentar; las claves de nube se entregan por separado y son distintas de las locales.

## Probar en esta computadora

La base `calificaciones` y los datos ficticios ya están creados. La API de demostración escucha en:

`http://localhost:8081/API_Calificaciones/api`

Abre `/salud` para comprobar el servidor y MySQL. Las cuentas y claves generadas están en `.local/calificaciones-accesos.txt`. No hay claves dentro del código, WAR, Dockerfile o colección Postman. `.local` está excluida de Git y Docker.

1. Abre NetBeans → **File → Open Project** y selecciona esta carpeta `API_Calificaciones`.
2. Elige Java/JDK 21 si el IDE pide resolver la plataforma. Las bibliotecas ya están en `lib`; no necesitas descargarlas otra vez.
3. **Clean and Build** genera `dist/API_Calificaciones.war`.
4. Para iniciar de forma reproducible, ejecuta en PowerShell, desde esta carpeta:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/start-local.ps1
```

El modificador `ExecutionPolicy` solo aplica a ese proceso. No cambia la configuración permanente de Windows.

Para detener el servidor antes de volver a compilar y desplegar:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/stop-local.ps1
```

La configuración usa `C:\apache-tomcat-11.0.27`, ya instalado. `CATALINA_HOME` contiene el programa Tomcat; `CATALINA_BASE` contiene la configuración, los logs y aplicaciones de **una instancia**. Aquí la instancia está en `.local/tomcat-calificaciones`, separada del trabajo BloodHealth. El puerto local es 8081 y solo escucha en esta computadora.

### Usar Run/F6 del IDE

El proyecto es un proyecto web Ant nativo. Para usar el despliegue administrado por el IDE necesitas registrar Tomcat 11 en **Tools → Servers** y seleccionarlo en **Project Properties → Run**. El proceso iniciado por NetBeans debe recibir `-Dapp.config=RUTA_ABSOLUTA/.local/calificaciones.properties` como opción Java (entre comillas si hay espacios). La alternativa reproducible y ya comprobada son los scripts anteriores; abrir/editar/compilar el proyecto en NetBeans no requiere configurar F6.

El control automático de ventanas de Windows no estuvo disponible durante la preparación. Se comprobó la compilación Ant de NetBeans, no una ejecución visual de F6.

## Funcionalidad

| Acción | Profesor | Coordinador |
| --- | --- | --- |
| Iniciar sesión y cambiar su contraseña | Sí | Sí |
| Ver grupos, alumnos y materias | Solo sus asignaciones activas | Todos, incluyendo bajas |
| Crear o modificar calificaciones | Solo sus grupos/materias y periodos abiertos | Todas las asignaciones activas; puede corregir periodos cerrados |
| Eliminar calificaciones | No | Sí, con versión y auditoría |
| Administrar profesores, alumnos, grupos, materias y ciclos | No | Sí |
| Inscribir y dar de baja alumnos | No | Sí |
| Consultar boleta de todas las materias y auditoría | No | Sí |

**DELETE de un catálogo significa baja lógica:** `activo=false`, sin perder relaciones ni historial. El coordinador puede reactivar con `PUT {"activo":true}`. DELETE de una calificación elimina el registro de captura y conserva su valor anterior en auditoría. No se permite capturar sobre un alumno, inscripción, materia, grupo, ciclo, asignación o periodo inactivo.

Cada profesor puede tener varias materias y varios grupos. Un alumno tiene una inscripción por ciclo. Las claves de una inscripción y la materia/grupo de una asignación son inmutables para evitar alterar el significado de calificaciones históricas. El cambio de grupo dentro del mismo ciclo requiere una ampliación específica del modelo; no se disfraza como una edición de historial.

## Archivos para el equipo

- [Contrato y ejemplos HTTP](docs/API.md).
- [OpenAPI 3.0](docs/openapi.json), importable en Postman e Insomnia.
- [Colección Postman](docs/postman_collection.json), con login que guarda el token.
- [Cliente Swift de ejemplo](docs/ios/APIClient.swift), con async/await y control de errores.
- [Integración con SwiftUI y SwiftData](docs/INTEGRACION_IOS.md).
- [Modelo relacional](docs/MODELO.md) y [DDL MySQL](database/schema.sql).
- [Despliegue gratuito en Northflank](docs/DESPLIEGUE.md), alternativa Railway y variables.
- [Requisitos del profesor y reparto de trabajo](docs/REQUISITOS.md).
- [Verificación realizada](docs/VERIFICACION.md).

## Otra computadora

Requiere JDK 21, NetBeans 25 con soporte web/Tomcat, Tomcat 11 y MySQL 8.0.16 o posterior. Ajusta las rutas de Tomcat y Ant de los scripts si cambian. Compila primero. Luego:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/init-local.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/start-local.ps1
```

`init-local.ps1` pide la clave root de MySQL por entrada oculta, crea una base independiente y un usuario limitado a ella, genera claves aleatorias y datos ficticios. Se niega a reemplazar una base o archivo de configuración existente. No cambia ninguna base previa. Para producción usa variables de entorno y `SEED_DEMO=false`.

## Pruebas y respaldos

Las pruebas escriben únicamente en `calificaciones_test` mediante el puerto 8082. No sustituyen MySQL por una base embebida:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/init-local.ps1 -Database calificaciones_test
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/start-local.ps1 -Database calificaciones_test -Port 8082
python tests/integration.py
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/stop-local.ps1 -Database calificaciones_test
```

La inicialización se hace solo la primera vez. El reporte se guarda en `.local/test-results.json`. Si no tienes `python` en PATH pero sí `uv`, puedes usar `uv run python tests/integration.py`.

Para respaldar la demo local: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/backup-local.ps1`. El SQL se guarda en `.local/backups`; contiene datos y hashes de credenciales, por lo que no debe publicarse.

## Decisiones y alcance

Se asumieron tres trimestres por ciclo, calificaciones de 0 a 10 con dos decimales y promedio simple. Una captura faltante es `null`, nunca cero; el promedio final se muestra solo al capturar todos los periodos activos. No son reglas impuestas por el PDF: son decisiones iniciales que el equipo puede ajustar.

Las sesiones duran ocho horas, se almacenan como hash SHA-256 y se revocan al cerrar sesión, cambiar la contraseña o desactivar el usuario. Las contraseñas usan PBKDF2-HMAC-SHA256 con sal aleatoria y 600 000 iteraciones. Las consultas usan parámetros y los nombres SQL provienen de listas cerradas. La API limita a diez intentos de login por correo cada cinco minutos, en memoria de una instancia; un despliegue de varias réplicas requeriría un límite compartido.

Este entregable es el backend. El proyecto Xcode, las pantallas SwiftUI, SwiftData, Figma y el logotipo corresponden al equipo iOS/diseño.
