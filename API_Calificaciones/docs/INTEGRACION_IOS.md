# Conectar la app SwiftUI

Agrega `ios/APIClient.swift` al target de Xcode. El cliente usa `URLSession`, `Codable`, `async/await`, tokens Bearer y convierte claves `snake_case` a propiedades Swift. Está preparado en Windows; el equipo debe compilarlo y probarlo en Xcode.

1. Usa `https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api` como `baseURL`. La API y MySQL ya están desplegados y verificados por HTTPS.
2. Presenta login. Guarda el `usuario` recibido para decidir qué navegación mostrar y el cliente conserva el token en memoria. No guardes contraseñas. Si recuerdan la sesión entre aperturas, almacenen el token en Keychain.
3. Para profesor: carga asignaciones → grupos/materias → inscripciones de un grupo → alumnos/capturas por periodo. Para coordinador: carga catálogos globales y boletas.
4. Para editar una nota, envía su `version` actual. Si recibes 409, recarga y pide que revisen el cambio; no hagas un reintento automático con una versión nueva.
5. Ante 401, vuelve al login y limpia los datos locales del usuario. Ante 403, muestra que esa acción no está permitida.
6. Para paginar, aumenta `offset` en `limit` hasta alcanzar `total`. No asumas que la primera página contiene toda la escuela.

Ejemplo, dentro de una tarea de una vista/modelo:

```swift
let api = APIClient(baseURL: URL(string: "https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api")!)
let resultado = try await api.login(email: email, password: password)
let pagina = try await api.asignaciones()
// Aplicar cambios de estado de SwiftUI en MainActor.
```

`localhost` en un iPhone o Mac se refiere a ese equipo, no a esta computadora Windows. La configuración local comprobada solo escucha en Windows. Para el equipo distribuido y la presentación usen la URL HTTPS pública. No desactiven globalmente App Transport Security para compensar una URL equivocada.

## SwiftData

El PDF exige SwiftData además de la API. Una integración sencilla es guardar en SwiftData una caché de los catálogos y calificaciones que el servidor autorizó para el usuario actual. Cada objeto local debe incluir el ID remoto y el ID del usuario propietario de la caché. Borren esa caché al cerrar sesión o cambiar de cuenta; no permitan que el siguiente profesor vea información de una sesión previa.

La API es la fuente de verdad para notas y permisos. En esta versión las escrituras requieren conexión. Un fallo de red debe conservar el formulario y mostrar «No se pudo guardar», sin presentar la nota como sincronizada. La edición offline con cola y resolución de conflictos queda fuera de este backend.

Los promedios del reporte se calculan en servidor. `null` significa pendiente, mientras `0` es una calificación capturada válida. Las fechas de actualización son ISO-8601 UTC; `fecha_inicio` y `fecha_fin` de un ciclo son fechas sin hora.
