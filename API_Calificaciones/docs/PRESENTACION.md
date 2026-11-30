# Integración y presentación

## Lo que debe recibir el equipo

- `API_Calificaciones.zip`: proyecto NetBeans, bibliotecas, WAR, esquema MySQL, contrato y colección Postman.
- `Guia_equipo_API_Calificaciones.pdf`: funcionamiento, roles y cobertura de los requisitos del profesor.
- URL base: `https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api`.
- Usuarios de demostración: `coordinador@demo.escuela`, `mate@demo.escuela` y `espanol@demo.escuela`. Mauricio comparte las contraseñas de nube por separado con su equipo; no van en el ZIP, GitHub, capturas ni presentación.

La raíz del dominio no es una pantalla web. Para comprobar el servidor se abre la URL base seguida de `/salud`; debe responder `estado: ok` y `base_de_datos: MySQL`.

## Antes de exponer

1. Importar `docs/postman_collection.json`; ya incluye la URL pública. Completar `email` y `password` e iniciar sesión. No exportar la colección con claves ni tokens.
2. En Xcode, configurar la misma URL base y probar login y listado en el iPhone o simulador con Internet. No usar `localhost` para conectar con la nube.
3. Confirmar que la app distingue coordinador y profesor, conserva la versión de cada nota y muestra los errores del servidor.
4. Probar SwiftData, navegación, vistas, modal, componentes y diseño exigidos por el PDF. El backend no demuestra por sí solo esos requisitos de iOS.
5. Mantener listos el ZIP, el PDF, Postman y el servidor/MySQL locales como respaldo. Hacer un ensayo con la misma red y dispositivos de la presentación.
6. Evitar cambios de código o configuración inmediatamente antes de presentar: un push a `main` activa una nueva compilación y despliegue.

## Demostración sugerida

1. Entrar como Matemáticas: mostrar los grupos de primero, segundo y tercero y una sola materia.
2. Abrir un alumno y capturar o editar una nota de un trimestre abierto. Guardar con la versión actual.
3. Entrar como coordinación: mostrar las dos materias, consultar la boleta y comprobar la nota recién guardada.
4. Mostrar la alta de un alumno y su inscripción a un grupo. Si se demuestra la baja, usar únicamente un alumno ficticio preparado para ello; la baja es lógica y conserva el historial.
5. Explicar que el servidor rechaza al profesor si intenta eliminar alumnos o cambiar notas de otra materia, aunque se envíe una petición fuera de la app.

## Disponibilidad

La API y MySQL funcionan en Northflank Sandbox gratuito. El proveedor indica que este plan no se suspende por inactividad: https://northflank.com/pricing. No necesitan dejar encendida la PC ni generar solicitudes artificiales. No pausar ni eliminar los recursos y no cambiar a un plan de pago.

El token de sesión dura ocho horas; si vence, se inicia sesión de nuevo. Eso no significa que el servidor esté apagado. Internet y la disponibilidad del proveedor siguen siendo necesarios.

## Mensaje para WhatsApp

Ya está desplegado el backend de calificaciones en Northflank, con MySQL. Les paso el proyecto y una guía. La URL base para Xcode/Postman es https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api . Para comprobar que funciona, agreguen /salud. Pasaron 114 pruebas locales y 46 comprobaciones en la nube, incluidos permisos y captura de notas. Les comparto las cuentas de prueba por separado. Falta que integremos y probemos el flujo desde iOS y completemos los requisitos de SwiftUI, SwiftData y Figma. El plan gratuito no se duerme por inactividad según Northflank.
