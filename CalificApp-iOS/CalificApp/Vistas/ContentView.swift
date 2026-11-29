import SwiftUI
import SwiftData

/// Decide qué pantalla mostrar: inicio de sesión o la app.
struct ContentView: View {
    @Environment(Sesion.self) private var sesion
    @Environment(\.modelContext) private var contexto

    var body: some View {
        Group {
            if sesion.usuario == nil {
                LoginView()
                    .transition(.opacity)
            } else {
                InicioView()
                    .transition(.move(edge: .trailing))
            }
        }
        .animation(.default, value: sesion.usuario?.id)
        .onChange(of: sesion.usuario?.id) { _, nuevo in
            // Al cerrar sesión se borra la copia local de cursos
            // para que el siguiente usuario no vea los datos del anterior.
            if nuevo == nil {
                try? contexto.delete(model: CursoGuardado.self)
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(Sesion())
        .modelContainer(for: [CursoGuardado.self, RegistroCaptura.self], inMemory: true)
}
