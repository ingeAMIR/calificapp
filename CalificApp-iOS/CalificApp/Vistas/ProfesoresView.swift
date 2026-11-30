import SwiftUI

/// Coordinación: lista de profesores activos. Desde aquí se crean, se abren para
/// editarlos (datos y clases) y se eliminan.
struct ProfesoresView: View {
    @Environment(Sesion.self) private var sesion

    @State private var profesores: [Usuario] = []
    @State private var asignaciones: [Asignacion] = []
    @State private var mostrarNuevo = false
    @State private var porEliminar: Usuario?
    @State private var cargando = false
    @State private var error: String?

    var body: some View {
        List {
            if let error {
                Section { MensajeAviso(texto: error) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                ForEach(profesores) { profesor in
                    NavigationLink(value: profesor) {
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(Paleta.primario.opacity(0.12))
                                    .frame(width: 40, height: 40)
                                Image(systemName: "person.fill")
                                    .foregroundStyle(Paleta.primario)
                            }
                            VStack(alignment: .leading) {
                                Text(profesor.nombre).font(.body.weight(.medium))
                                Text("\(clases(de: profesor)) clase(s) · \(profesor.email)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            porEliminar = profesor
                        } label: {
                            Label("Eliminar", systemImage: "trash")
                        }
                    }
                }
            } footer: {
                Text("Toca un profesor para editar sus datos y sus clases. Desliza a la izquierda para eliminarlo.")
            }
        }
        .overlay { if cargando && profesores.isEmpty { ProgressView() } }
        .scrollContentBackground(.hidden)
        .background(Paleta.fondo)
        .navigationTitle("Profesores")
        .navigationDestination(for: Usuario.self) { profesor in
            ProfesorDetalleView(profesor: profesor) { await recargar() }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { mostrarNuevo = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $mostrarNuevo) {
            NuevoProfesorView { await recargar() }
        }
        .confirmationDialog("¿Eliminar a \(porEliminar?.nombre ?? "")?",
                            isPresented: Binding(get: { porEliminar != nil }, set: { if !$0 { porEliminar = nil } }),
                            titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) {
                if let p = porEliminar { Task { await eliminar(p) } }
            }
        } message: {
            Text("También se le quitarán sus clases y ya no podrá iniciar sesión. Las calificaciones capturadas se conservan.")
        }
        .refreshable { await recargar() }
        .task { await recargar() }
    }

    private func clases(de profesor: Usuario) -> Int {
        asignaciones.filter { a in
            a.profesorId == profesor.id
                && sesion.grupos[a.grupoId]?.activo == true
                && sesion.materias[a.materiaId]?.activo == true
        }.count
    }

    private func eliminar(_ profesor: Usuario) async {
        do {
            try await ProfesorDetalleView.eliminarProfesor(profesor, sesion: sesion)
            error = nil
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        await recargar()
    }

    private func recargar() async {
        cargando = true
        do {
            let lista: [Usuario] = try await sesion.api.lista("usuarios", filtros: ["rol": "PROFESOR", "activo": "true"])
            profesores = lista.filter { $0.activo != false }.sorted { $0.nombre < $1.nombre }
            asignaciones = try await sesion.api.lista("asignaciones", filtros: ["activo": "true"])
            try await sesion.cargarCatalogos(esCoordinador: true)
            error = nil
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        cargando = false
    }
}
