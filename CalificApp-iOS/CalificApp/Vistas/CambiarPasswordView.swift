import SwiftUI

/// Cualquier usuario: cambiar su propia contraseña. La API cierra todas sus sesiones.
struct CambiarPasswordView: View {
    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var dismiss

    @State private var actual = ""
    @State private var nueva = ""
    @State private var confirmar = ""
    @State private var guardando = false
    @State private var error: String?

    private struct Cuerpo: Encodable { let actual: String; let nueva: String }

    var body: some View {
        NavigationStack {
            Form {
                if let error { MensajeAviso(texto: error).listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
                SecureField("Contraseña actual", text: $actual)
                SecureField("Nueva contraseña (mín. 12)", text: $nueva)
                SecureField("Confirmar nueva contraseña", text: $confirmar)
                Section {
                    Button { Task { await guardar() } } label: {
                        HStack { Text("Cambiar contraseña"); if guardando { Spacer(); ProgressView() } }
                    }
                    .disabled(guardando)
                } footer: {
                    Text("Al cambiarla se cerrará tu sesión y tendrás que entrar de nuevo.")
                }
            }
            .navigationTitle("Cambiar contraseña")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } } }
        }
    }

    private func guardar() async {
        guard !actual.isEmpty else { error = "Escribe tu contraseña actual."; return }
        guard (12...128).contains(nueva.count) else { error = "La nueva contraseña debe tener entre 12 y 128 caracteres."; return }
        guard nueva == confirmar else { error = "Las contraseñas no coinciden."; return }
        guardando = true
        do {
            let _: MensajeAPI = try await sesion.api.guardar("auth/password", metodo: "PUT", cuerpo: Cuerpo(actual: actual, nueva: nueva))
            dismiss()
            await sesion.cerrarSesion()
        } catch { self.error = sesion.mensaje(de: error) }
        guardando = false
    }
}
