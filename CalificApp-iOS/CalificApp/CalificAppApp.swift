import SwiftUI
import SwiftData

@main
struct CalificAppApp: App {
    /// Estado compartido de la sesión (usuario, catálogos, cliente de la API).
    @State private var sesion = Sesion()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(sesion)
                .tint(Paleta.primario)
                .preferredColorScheme(.light)
        }
        // SwiftData: almacenamiento local.
        .modelContainer(for: [CursoGuardado.self, RegistroCaptura.self])
    }
}
