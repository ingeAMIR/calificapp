import SwiftUI

/// Coordinación: lista de materias activas, alta y baja (lógica) de materias.
struct MateriasView: View {
    @Environment(Sesion.self) private var sesion

    @State private var mostrarNueva = false
    @State private var porEliminar: Materia?
    @State private var eliminando: Int?
    @State private var porRenombrar: Materia?
    @State private var nuevoNombre = ""
    @State private var error: String?

    private var materias: [Materia] {
        sesion.materias.values.filter(\.activo).sorted { $0.nombre < $1.nombre }
    }

    var body: some View {
        List {
            if let error {
                Section { MensajeAviso(texto: error) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                ForEach(materias) { materia in
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Paleta.primario.opacity(0.12))
                                .frame(width: 40, height: 40)
                            Image(systemName: "book.closed.fill")
                                .foregroundStyle(Paleta.primario)
                        }
                        Text(materia.nombre).font(.body.weight(.medium))
                        Spacer()
                        if eliminando == materia.id { ProgressView() }
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            porEliminar = materia
                        } label: {
                            Label("Eliminar", systemImage: "trash")
                        }
                        Button {
                            nuevoNombre = materia.nombre
                            porRenombrar = materia
                        } label: {
                            Label("Renombrar", systemImage: "pencil")
                        }
                        .tint(Paleta.primario)
                    }
                }
            } footer: {
                Text("Desliza una materia a la izquierda para renombrarla o eliminarla. Sus calificaciones se conservan en el historial.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Paleta.fondo)
        .navigationTitle("Materias")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { mostrarNueva = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $mostrarNueva) {
            NuevaMateriaView { }
        }
        .confirmationDialog("¿Eliminar \(porEliminar?.nombre ?? "")?",
                            isPresented: Binding(get: { porEliminar != nil }, set: { if !$0 { porEliminar = nil } }),
                            titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) {
                if let m = porEliminar { Task { await eliminar(m) } }
            }
        } message: {
            Text("Ya no se podrá asignar a profesores. Las clases que ya la tengan dejarán de mostrarse.")
        }
        .alert("Renombrar materia",
               isPresented: Binding(get: { porRenombrar != nil }, set: { if !$0 { porRenombrar = nil } })) {
            TextField("Nombre", text: $nuevoNombre)
            Button("Guardar") {
                if let m = porRenombrar { Task { await renombrar(m) } }
            }
            Button("Cancelar", role: .cancel) { }
        }
        .refreshable { await recargar() }
    }

    private struct CambioNombre: Encodable { let nombre: String }

    private func renombrar(_ materia: Materia) async {
        let n = nuevoNombre.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, n != materia.nombre else { return }
        if materias.contains(where: { $0.id != materia.id && $0.nombre.caseInsensitiveCompare(n) == .orderedSame }) {
            error = "Ya existe una materia con ese nombre."
            return
        }
        do {
            let _: Materia = try await sesion.api.guardar("materias/\(materia.id)", metodo: "PUT", cuerpo: CambioNombre(nombre: n))
            error = nil
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        await recargar()
    }

    private func eliminar(_ materia: Materia) async {
        eliminando = materia.id
        do {
            try await sesion.api.eliminar("materias/\(materia.id)")
            error = nil
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        await recargar()
        eliminando = nil
    }

    private func recargar() async {
        do {
            try await sesion.cargarCatalogos(esCoordinador: true)
        } catch {
            self.error = sesion.mensaje(de: error)
        }
    }
}
