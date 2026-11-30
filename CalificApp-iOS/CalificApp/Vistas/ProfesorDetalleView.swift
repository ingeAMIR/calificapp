import SwiftUI

/// Coordinación: editar los datos de un profesor y administrar sus clases
/// (un profesor puede tener varias materias en varios grupos).
struct ProfesorDetalleView: View {
    let profesor: Usuario
    let alCambiar: () async -> Void

    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var dismiss

    @State private var nombre = ""
    @State private var email = ""
    @State private var password = ""
    @State private var asignaciones: [Asignacion] = []
    @State private var materiaId = 0
    @State private var grupoId = 0
    @State private var guardando = false
    @State private var agregando = false
    @State private var confirmarEliminar = false
    @State private var error: String?
    @State private var aviso: String?

    private struct Clase: Identifiable {
        let asignacion: Asignacion
        let grupo: Grupo
        let materia: Materia
        var id: Int { asignacion.id }
    }

    private var materias: [Materia] {
        sesion.materias.values.filter(\.activo).sorted { $0.nombre < $1.nombre }
    }

    private var clases: [Clase] {
        asignaciones.compactMap { a -> Clase? in
            guard let g = sesion.grupos[a.grupoId], g.activo,
                  let m = sesion.materias[a.materiaId], m.activo else { return nil }
            return Clase(asignacion: a, grupo: g, materia: m)
        }
        .sorted { ($0.grupo.grado, $0.grupo.nombre, $0.materia.nombre) < ($1.grupo.grado, $1.grupo.nombre, $1.materia.nombre) }
    }

    var body: some View {
        List {
            if let error {
                Section { MensajeAviso(texto: error) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            if let aviso {
                Section { MensajeAviso(texto: aviso, color: Paleta.exito, icono: "checkmark.circle") }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section("Datos") {
                TextField("Nombre", text: $nombre)
                TextField("Correo", text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("Nueva contraseña (opcional, mín. 12)", text: $password)
                Button {
                    Task { await guardarDatos() }
                } label: {
                    HStack {
                        Text("Guardar cambios")
                        if guardando { Spacer(); ProgressView() }
                    }
                }
                .disabled(guardando)
            }

            Section {
                if clases.isEmpty {
                    Text("Sin clases asignadas").foregroundStyle(.secondary)
                }
                ForEach(clases) { clase in
                    HStack {
                        Image(systemName: "book.closed.fill").foregroundStyle(Paleta.primario)
                        Text(clase.materia.nombre)
                        Spacer()
                        Text(clase.grupo.titulo).foregroundStyle(.secondary)
                    }
                    .swipeActions {
                        Button(role: .destructive) {
                            Task { await quitar(clase.asignacion) }
                        } label: {
                            Label("Quitar", systemImage: "minus.circle")
                        }
                    }
                }
            } header: {
                Text("Clases")
            } footer: {
                Text("Desliza una clase a la izquierda para quitársela.")
            }

            Section("Agregar clase") {
                Picker("Materia", selection: $materiaId) {
                    Text("Elegir").tag(0)
                    ForEach(materias) { Text($0.nombre).tag($0.id) }
                }
                Picker("Grupo", selection: $grupoId) {
                    Text("Elegir").tag(0)
                    ForEach(sesion.gruposOrdenados) { Text($0.titulo).tag($0.id) }
                }
                Button {
                    Task { await agregarClase() }
                } label: {
                    HStack {
                        Label("Asignar clase", systemImage: "plus.circle.fill")
                        if agregando { Spacer(); ProgressView() }
                    }
                }
                .disabled(materiaId == 0 || grupoId == 0 || agregando)
            }

            Section {
                Button("Eliminar profesor", role: .destructive) { confirmarEliminar = true }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Paleta.fondo)
        .navigationTitle(profesor.nombre)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("¿Eliminar a \(profesor.nombre)?", isPresented: $confirmarEliminar, titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) { Task { await eliminar() } }
        } message: {
            Text("También se le quitarán sus clases y ya no podrá iniciar sesión. Las calificaciones capturadas se conservan.")
        }
        .refreshable { await cargarClases() }
        .task {
            nombre = profesor.nombre
            email = profesor.email
            await cargarClases()
        }
    }

    // MARK: Acciones

    private struct CambioProfesor: Encodable {
        let nombre: String
        let email: String
        let password: String?
    }

    private struct NuevaAsignacion: Encodable {
        let profesorId: Int
        let grupoId: Int
        let materiaId: Int
    }

    private func guardarDatos() async {
        let n = nombre.trimmingCharacters(in: .whitespaces)
        let e = email.trimmingCharacters(in: .whitespaces).lowercased()
        guard !n.isEmpty, e.contains("@"), e.contains(".") else {
            error = "Revisa el nombre y el correo."
            return
        }
        guard password.isEmpty || (12...128).contains(password.count) else {
            error = "La contraseña debe tener entre 12 y 128 caracteres."
            return
        }
        guardando = true
        error = nil
        aviso = nil
        do {
            let _: Usuario = try await sesion.api.guardar("usuarios/\(profesor.id)", metodo: "PUT",
                cuerpo: CambioProfesor(nombre: n, email: e, password: password.isEmpty ? nil : password))
            password = ""
            aviso = "Datos guardados."
            await alCambiar()
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        guardando = false
    }

    private func agregarClase() async {
        if clases.contains(where: { $0.grupo.id == grupoId && $0.materia.id == materiaId }) {
            error = "El profesor ya tiene esa clase."
            return
        }
        agregando = true
        error = nil
        aviso = nil
        do {
            let _: Asignacion = try await sesion.api.guardar("asignaciones", metodo: "POST",
                cuerpo: NuevaAsignacion(profesorId: profesor.id, grupoId: grupoId, materiaId: materiaId))
            materiaId = 0
            grupoId = 0
            await cargarClases()
            await alCambiar()
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        agregando = false
    }

    private func quitar(_ asignacion: Asignacion) async {
        do {
            try await sesion.api.eliminar("asignaciones/\(asignacion.id)")
            error = nil
            await cargarClases()
            await alCambiar()
        } catch {
            self.error = sesion.mensaje(de: error)
        }
    }

    private func eliminar() async {
        do {
            try await Self.eliminarProfesor(profesor, sesion: sesion)
            await alCambiar()
            dismiss()
        } catch {
            self.error = sesion.mensaje(de: error)
        }
    }

    private func cargarClases() async {
        do {
            let lista: [Asignacion] = try await sesion.api.lista("asignaciones",
                filtros: ["profesor_id": String(profesor.id), "activo": "true"])
            asignaciones = lista.filter { $0.profesorId == profesor.id && $0.activo }
        } catch {
            self.error = sesion.mensaje(de: error)
        }
    }

    /// Quita las clases activas del profesor y después lo desactiva
    /// (la API hace bajas lógicas para conservar el historial).
    static func eliminarProfesor(_ profesor: Usuario, sesion: Sesion) async throws {
        let suyas: [Asignacion] = try await sesion.api.lista("asignaciones",
            filtros: ["profesor_id": String(profesor.id), "activo": "true"])
        for a in suyas where a.profesorId == profesor.id && a.activo {
            try await sesion.api.eliminar("asignaciones/\(a.id)")
        }
        try await sesion.api.eliminar("usuarios/\(profesor.id)")
    }
}
