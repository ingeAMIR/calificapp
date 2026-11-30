import SwiftUI

/// Hoja modal (solo coordinador) para dar de alta un grupo en el ciclo escolar actual.
struct NuevoGrupoView: View {
    let alGuardar: () async -> Void

    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var dismiss

    @State private var grado = 1
    @State private var nombre = ""
    @State private var guardando = false
    @State private var error: String?

    /// Ciclo de los grupos activos más recientes (la app no maneja ciclos aparte).
    private var cicloActual: Int? {
        sesion.grupos.values.filter(\.activo).map(\.cicloId).max()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 54))
                        .foregroundStyle(Paleta.primario, Paleta.acento)
                        .padding(.top, 10)

                    HStack {
                        Label("Grado", systemImage: "number")
                            .foregroundStyle(Paleta.primario)
                        Spacer()
                        Picker("Grado", selection: $grado) {
                            ForEach(1...3, id: \.self) { Text("\($0)°").tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 160)
                    }
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 14))

                    CampoTexto(titulo: "Nombre del grupo (ej. A, B)", icono: "textformat", texto: $nombre)

                    Text("Después de crearlo, el grado ya no se puede cambiar.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if let error {
                        MensajeAviso(texto: error)
                    }

                    BotonPrincipal(titulo: "Registrar grupo", icono: "checkmark", cargando: guardando) {
                        Task { await guardar() }
                    }
                }
                .padding()
            }
            .background(Paleta.fondo)
            .navigationTitle("Nuevo grupo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
        }
    }

    private struct NuevoGrupo: Encodable {
        let cicloId: Int
        let grado: Int
        let nombre: String
    }

    private func guardar() async {
        let n = nombre.trimmingCharacters(in: .whitespaces).uppercased()
        guard !n.isEmpty else {
            error = "Escribe el nombre del grupo."
            return
        }
        guard let ciclo = cicloActual else {
            error = "No hay un ciclo escolar activo para crear el grupo."
            return
        }
        if sesion.gruposOrdenados.contains(where: { $0.grado == grado && $0.nombre.uppercased() == n }) {
            error = "Ya existe el grupo \(grado)° \(n)."
            return
        }
        guardando = true
        error = nil
        do {
            let _: Grupo = try await sesion.api.guardar("grupos", metodo: "POST",
                                                         cuerpo: NuevoGrupo(cicloId: ciclo, grado: grado, nombre: n))
            try? await sesion.cargarCatalogos(esCoordinador: true)
            await alGuardar()
            dismiss()
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        guardando = false
    }
}
