import SwiftUI

/// Coordinación: corregir los datos de un alumno y cambiarlo de grupo.
/// El grupo de una inscripción no se puede modificar en la API, así que el cambio
/// da de baja la inscripción actual y crea una nueva en el grupo elegido.
struct EditarAlumnoView: View {
    let item: AlumnoEnCurso
    let alGuardar: () async -> Void

    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var dismiss

    @State private var matricula = ""
    @State private var nombre = ""
    @State private var apellidos = ""
    @State private var grupoId = 0
    @State private var guardando = false
    @State private var error: String?

    private struct Datos: Encodable { let matricula: String; let nombre: String; let apellidos: String }
    private struct NuevaInscripcion: Encodable { let alumnoId: Int; let grupoId: Int; let cicloId: Int }

    var body: some View {
        NavigationStack {
            Form {
                if let error { MensajeAviso(texto: error).listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
                Section("Datos") {
                    TextField("Matrícula", text: $matricula).textInputAutocapitalization(.characters)
                    TextField("Nombre", text: $nombre)
                    TextField("Apellidos", text: $apellidos)
                }
                Section {
                    Picker("Grupo", selection: $grupoId) {
                        ForEach(sesion.gruposOrdenados) { Text($0.titulo).tag($0.id) }
                    }
                } header: { Text("Grupo") } footer: {
                    Text("Si lo cambias de grupo, sus calificaciones anteriores se conservan en el historial.")
                }
            }
            .navigationTitle("Editar alumno")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if guardando { ProgressView() } else { Button("Guardar") { Task { await guardar() } } }
                }
            }
            .task {
                matricula = item.alumno.matricula
                nombre = item.alumno.nombre
                apellidos = item.alumno.apellidos
                grupoId = item.curso.grupo.id
            }
        }
    }

    private func guardar() async {
        let m = matricula.trimmingCharacters(in: .whitespaces)
        let n = nombre.trimmingCharacters(in: .whitespaces)
        let a = apellidos.trimmingCharacters(in: .whitespaces)
        guard !m.isEmpty, !n.isEmpty, !a.isEmpty else { error = "Completa matrícula, nombre y apellidos."; return }
        guardando = true
        error = nil
        do {
            if m != item.alumno.matricula || n != item.alumno.nombre || a != item.alumno.apellidos {
                let _: Alumno = try await sesion.api.guardar("alumnos/\(item.alumno.id)", metodo: "PUT",
                    cuerpo: Datos(matricula: m, nombre: n, apellidos: a))
            }
            if grupoId != item.curso.grupo.id, let grupo = sesion.grupos[grupoId] {
                try await sesion.api.eliminar("inscripciones/\(item.inscripcionId)")
                let _: Inscripcion = try await sesion.api.guardar("inscripciones", metodo: "POST",
                    cuerpo: NuevaInscripcion(alumnoId: item.alumno.id, grupoId: grupo.id, cicloId: grupo.cicloId))
            }
            await alGuardar()
            dismiss()
        } catch { self.error = sesion.mensaje(de: error) }
        guardando = false
    }
}
