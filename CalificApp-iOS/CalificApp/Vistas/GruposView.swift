import SwiftUI

/// Coordinación: lista de grupos activos. Crear, renombrar y eliminar (baja lógica).
struct GruposView: View {
    @Environment(Sesion.self) private var sesion

    @State private var mostrarNuevo = false
    @State private var porEliminar: Grupo?
    @State private var porRenombrar: Grupo?
    @State private var nuevoNombre = ""
    @State private var error: String?

    var body: some View {
        List {
            if let error {
                Section { MensajeAviso(texto: error) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                ForEach(sesion.gruposOrdenados) { grupo in
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Paleta.acento.opacity(0.18))
                                .frame(width: 40, height: 40)
                            Text("\(grupo.grado)°")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Paleta.primario)
                        }
                        Text("Grupo \(grupo.titulo)").font(.body.weight(.medium))
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            porEliminar = grupo
                        } label: {
                            Label("Eliminar", systemImage: "trash")
                        }
                        Button {
                            nuevoNombre = grupo.nombre
                            porRenombrar = grupo
                        } label: {
                            Label("Renombrar", systemImage: "pencil")
                        }
                        .tint(Paleta.primario)
                    }
                }
            } footer: {
                Text("Desliza un grupo a la izquierda para renombrarlo o eliminarlo. Al eliminarlo, sus clases dejan de mostrarse; las calificaciones se conservan.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Paleta.fondo)
        .navigationTitle("Grupos")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { mostrarNuevo = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $mostrarNuevo) {
            NuevoGrupoView { }
        }
        .confirmationDialog("¿Eliminar el grupo \(porEliminar?.titulo ?? "")?",
                            isPresented: Binding(get: { porEliminar != nil }, set: { if !$0 { porEliminar = nil } }),
                            titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) {
                if let g = porEliminar { Task { await eliminar(g) } }
            }
        } message: {
            Text("Sus clases dejarán de mostrarse y ya no se podrán asignar profesores a este grupo.")
        }
        .alert("Renombrar grupo",
               isPresented: Binding(get: { porRenombrar != nil }, set: { if !$0 { porRenombrar = nil } })) {
            TextField("Nombre", text: $nuevoNombre)
            Button("Guardar") {
                if let g = porRenombrar { Task { await renombrar(g) } }
            }
            Button("Cancelar", role: .cancel) { }
        } message: {
            Text("El grado no se puede cambiar.")
        }
        .refreshable { await recargar() }
    }

    private struct CambioNombre: Encodable { let nombre: String }

    private func renombrar(_ grupo: Grupo) async {
        let n = nuevoNombre.trimmingCharacters(in: .whitespaces).uppercased()
        guard !n.isEmpty, n != grupo.nombre else { return }
        if sesion.gruposOrdenados.contains(where: { $0.id != grupo.id && $0.grado == grupo.grado && $0.nombre.uppercased() == n }) {
            error = "Ya existe el grupo \(grupo.grado)° \(n)."
            return
        }
        do {
            let _: Grupo = try await sesion.api.guardar("grupos/\(grupo.id)", metodo: "PUT", cuerpo: CambioNombre(nombre: n))
            error = nil
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        await recargar()
    }

    private func eliminar(_ grupo: Grupo) async {
        do {
            try await sesion.api.eliminar("grupos/\(grupo.id)")
            error = nil
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        await recargar()
    }

    private func recargar() async {
        do {
            try await sesion.cargarCatalogos(esCoordinador: true)
        } catch {
            self.error = sesion.mensaje(de: error)
        }
    }
}
