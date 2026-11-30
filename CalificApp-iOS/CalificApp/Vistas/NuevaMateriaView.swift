import SwiftUI

/// Hoja modal (solo coordinador) para dar de alta una materia.
struct NuevaMateriaView: View {
    let alGuardar: () async -> Void

    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var dismiss

    @State private var nombre = ""
    @State private var guardando = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Image(systemName: "book.closed")
                        .font(.system(size: 54))
                        .foregroundStyle(Paleta.primario, Paleta.acento)
                        .padding(.top, 10)

                    CampoTexto(titulo: "Nombre de la materia", icono: "book", texto: $nombre)

                    if let error {
                        MensajeAviso(texto: error)
                    }

                    BotonPrincipal(titulo: "Registrar materia", icono: "checkmark", cargando: guardando) {
                        Task { await guardar() }
                    }
                }
                .padding()
            }
            .background(Paleta.fondo)
            .navigationTitle("Nueva materia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
        }
    }

    private struct NuevaMateria: Encodable { let nombre: String }

    private func guardar() async {
        let n = nombre.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else {
            error = "Escribe el nombre de la materia."
            return
        }
        if sesion.materias.values.filter(\.activo).contains(where: { $0.nombre.caseInsensitiveCompare(n) == .orderedSame }) {
            error = "Ya existe una materia con ese nombre."
            return
        }
        guardando = true
        error = nil
        do {
            let _: Materia = try await sesion.api.guardar("materias", metodo: "POST", cuerpo: NuevaMateria(nombre: n))
            try? await sesion.cargarCatalogos(esCoordinador: true)
            await alGuardar()
            dismiss()
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        guardando = false
    }
}
