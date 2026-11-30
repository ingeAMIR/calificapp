# Publicar gratis y sin suspensión por inactividad

Preferencia confirmada por el usuario: **solo gratuito**, cuenta GitHub **MauAG13**. No se autorizó contratar un plan de pago.

Revisión del 28 de noviembre de 2026: Northflank publica un plan **Sandbox** con dos servicios, una base de datos y funcionamiento sin suspensión, dentro de su cupo gratuito. Su página actual indica que requiere un método de pago válido para prevenir abuso; algunos textos indexados todavía dicen que no pide tarjeta. Confirma lo que indique el alta de tu cuenta. La gratuidad no equivale a una garantía de disponibilidad o SLA. [Precios vigentes](https://northflank.com/pricing).

## Northflank

Despliegue completado y verificado el 29 de noviembre de 2026 (America/Mexico_City): proyecto `Default`, región US - Central, servicio `api-calificaciones` y addon `mysql-calificaciones`, ambos marcados **Free**. URL base: `https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api`.

Configuración aplicada: API de 256 MB, 0.1 vCPU y una instancia; MySQL 8.0.46 de 512 MB, 6 GB persistentes, TLS y acceso privado. Las cinco credenciales internas se copiaron a las variables de runtime del servicio; no se creó un grupo de secretos enlazado. Si se rotan las credenciales del addon, hay que actualizar esas variables y desplegar de nuevo. Las claves iniciales de los usuarios de demostración están en el archivo privado `.local/northflank-accesos.json`, excluido de Git, Docker y ZIP.

La imagen de este repositorio incluye Java 21, Tomcat 11 y la API; MySQL se crea como un servicio independiente y persistente.

1. Crear/iniciar sesión en Northflank. Elegir **Sandbox gratuito**. Si el panel ofrece un recurso de pago o obliga a cambiar de plan, detener ese paso.
2. Conectar GitHub **MauAG13** y autorizar únicamente el repositorio **API_Calificaciones**.
3. Crear un proyecto en **Northflank Cloud**, dentro de Sandbox, en una región de América disponible. Nombre sugerido: `calificaciones-secundaria`.
4. Crear un **addon MySQL**, elegir **8.0.46** si está disponible (la versión probada), habilitar TLS y mantenerlo privado. Usar el tamaño gratuito que permita la cuenta y una base llamada `calificaciones`. Guardar almacenamiento persistente. No elegir el MySQL más reciente sin revisar compatibilidad.
5. Crear un servicio **Combined / build and deploy** desde el repositorio, rama `main`, contexto de construcción `/`, Dockerfile `/Dockerfile`. Una réplica; plan gratuito. Publicar el puerto HTTP **8080** y activar el dominio HTTPS generado por Northflank.
6. Vincular las credenciales **internas** del addon mediante un grupo de secretos de runtime, usando los alias siguientes:

| Secreto de conexión MySQL | Variable esperada por la API |
| --- | --- |
| host | `MYSQLHOST` |
| port | `MYSQLPORT` |
| database | `MYSQLDATABASE` |
| username | `MYSQLUSER` |
| password | `MYSQLPASSWORD` |

7. Agregar estas variables privadas de runtime; no son build arguments:

```dotenv
PORT=8080
MYSQL_SSL_MODE=REQUIRED
MYSQL_ALLOW_PUBLIC_KEY_RETRIEVAL=false
DB_AUTO_INIT=true
BOOTSTRAP_EMAIL=coordinador@demo.escuela
BOOTSTRAP_NAME=Coordinacion de secundaria
BOOTSTRAP_PASSWORD=UNA_CLAVE_ALEATORIA_NUEVA_DE_12_O_MAS_CARACTERES
SEED_DEMO=true
DEMO_PASSWORD=OTRA_CLAVE_ALEATORIA_NUEVA_DE_12_O_MAS_CARACTERES
JAVA_OPTS=-Xms32m -Xmx128m -Dfile.encoding=UTF-8 -Duser.timezone=UTC
```

`SEED_DEMO=true` es apropiado para la exposición: solo genera nombres ficticios. Para una base sin alumnos de demostración usa `false` y omite `DEMO_PASSWORD`. El coordinador inicial se crea solo cuando `usuarios` está vacía; reiniciar no duplica ni reinicia usuarios o contraseñas. Cambiar `BOOTSTRAP_PASSWORD` después no cambia una cuenta existente: usa el endpoint autenticado de contraseña.

8. Configurar un health check de tipo **Readiness Probe**, HTTP en `/API_Calificaciones/api/salud`, puerto 8080, demora inicial 120 segundos, intervalo 60, timeout 10 y máximo 3 fallos. Usar una réplica y mantener desactivadas las opciones que reduzcan instancias a cero.
9. Desplegar. Revisar los logs si `/salud` no responde 200; la creación inicial de MySQL/tablas y hashes puede tardar. No reemplazar MySQL por otro motor.
10. Copiar el dominio **real** a Xcode y Postman. Verificar login de ambos roles, captura y lectura desde un dispositivo. Reiniciar solo la API y confirmar que las notas siguen ahí. Volver a probar después de un periodo sin tráfico.

Referencia oficial: [MySQL, TLS y vinculación de secretos](https://northflank.com/docs/v1/application/databases-and-persistence/deploy-databases-on-northflank/deploy-mysql-on-northflank).

La cuenta dispone del cupo Sandbox y ambos recursos se crearon dentro del plan gratuito. Northflank publica «Always on, no sleeping» para este plan: no necesita pings artificiales ni mantener encendida la computadora. Esto no evita interrupciones por mantenimiento, incidentes o cambios futuros del proveedor. Las pruebas públicas verificaron HTTPS, login, permisos, lectura/escritura real y reportes; el detalle está en `docs/VERIFICACION.md`.

## Railway, alternativa si cambia el presupuesto

El plan gratuito de Railway duerme al estar inactivo, por lo que **no cumple la preferencia actual**. Hobby parte de US$5/mes y el consumo de API + MySQL puede costar más. Para mantenerlo encendido habría que usar un plan que permita desactivar Serverless. [Free](https://docs.railway.com/pricing/free-plan), [precios](https://docs.railway.com/pricing), [Serverless](https://docs.railway.com/deployments/serverless).

Se incluye `railway.json` por portabilidad. En Railway se crean MySQL y un servicio Docker desde el repositorio; las variables `MYSQLHOST`, `MYSQLPORT`, `MYSQLDATABASE`, `MYSQLUSER`, `MYSQLPASSWORD` se enlazan al servicio MySQL. El health check ya está declarado. Se conserva el mismo prefijo `/API_Calificaciones/api`. No actives Railway de pago sin una nueva decisión del usuario.

## Respaldo para la presentación

Conservar el WAR y la base local, además de un respaldo SQL privado. Si falla el proveedor o Internet, la demo local y Postman funcionan en esta computadora. Esto es un respaldo de la exposición, no sustituye la URL pública para otros integrantes o dispositivos.
