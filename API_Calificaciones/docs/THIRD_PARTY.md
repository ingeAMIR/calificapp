# Dependencias del ejemplo de clase

Los JAR de `lib/` se copiaron de `API_BloodHealth.zip`, subcarpeta `deploy/lib`. No se copiaron claves, fuentes de salud, datos, configuraciones privadas ni binarios compilados de la aplicación anterior.

Se conservan Jersey 4.0.0, Jakarta REST 4.0.0, HK2 4.0.0-M3 y sus dependencias, Gson 2.8.0, Jackson 2.19.1 y MySQL Connector/J 8.0.26. Los archivos de licencias/avisos internos de los JAR se conservan. La tarea CopyLibs viene del proyecto de NetBeans aportado. Servlet API se obtiene de Tomcat 11 y no se empaqueta como biblioteca de la app.

Las versiones se mantuvieron para reproducir la tecnología de clase y compilar sin resolver dependencias de Internet. No se hizo una auditoría de vulnerabilidades de estas versiones. Antes de usar datos reales de una escuela conviene actualizar y auditar dependencias, configurar respaldos remotos, política de retención y recuperación de contraseñas; este entregable se verificó con datos ficticios para la presentación.
