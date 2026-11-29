import SwiftUI

/// Hoja modal (solo coordinador) para dar de alta un alumno e inscribirlo en un grupo.
struct NuevoAlumnoView: View {
    let grupoInicial: Grupo
    let alGuardar: () async -> Void

    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var dismiss

    @State private var matricula = ""
    @State private var nombre = ""
    @State private var apellidos = ""
    @State private var grupoId = 0
    @State private var guardando = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Image(systemName: "person.crop.circle.badge.plus")
                        .font(.system(size: 54))
                        .foregroundStyle(Paleta.primario, Paleta.acento)
                        .padding(.top, 10)

                    CampoTexto(titulo: "Matrícula", icono: "number", texto: $matricula)
                    CampoTexto(titulo: "Nombre(s)", icono: "person", texto: $nombre)
                    CampoTexto(titulo: "Apellidos", icono: "person.2", texto: $apellidos)

                    HStack {
                        Label("Grupo", systemImage: "square.grid.2x2")
                            .foregroundStyle(Paleta.primario)
                        Spacer()
                        Picker("Grupo", selection: $grupoId) {
                            ForEach(sesion.gruposOrdenados) { grupo in
                                Text(grupo.titulo).tag(grupo.id)
                            }
                        }
                    }
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 14))

                    if let error {
                        MensajeAviso(texto: error)
                    }

                    BotonPrincipal(titulo: "Registrar alumno", icono: "checkmark", cargando: guardando) {
                        Task { await guardar() }
                    }
                }
                .padding()
            }
            .background(Paleta.fondo)
            .navigationTitle("Nuevo alumno")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
            .onAppear { if grupoId == 0 { grupoId = grupoInicial.id } }
        }
    }

    private struct NuevoAlumno: Encodable {
        let matricula: String
        let nombre: String
        let apellidos: String
    }

    private struct NuevaInscripcion: Encodable {
        let alumnoId: Int
        let grupoId: Int
        let cicloId: Int
    }

    private func guardar() async {
        let m = matricula.trimmingCharacters(in: .whitespaces)
        let n = nombre.trimmingCharacters(in: .whitespaces)
        let a = apellidos.trimmingCharacters(in: .whitespaces)
        guard !m.isEmpty, !n.isEmpty, !a.isEmpty else {
            error = "Llena matrícula, nombre y apellidos."
            return
        }
        guard let grupo = sesion.grupos[grupoId] else {
            error = "Elige un grupo."
            return
        }
        guardando = true
        error = nil
        do {
            let alumno: Alumno = try await sesion.api.guardar("alumnos", metodo: "POST",
                                                              cuerpo: NuevoAlumno(matricula: m, nombre: n, apellidos: a))
            do {
                let _: Inscripcion = try await sesion.api.guardar("inscripciones", metodo: "POST",
                    cuerpo: NuevaInscripcion(alumnoId: alumno.id, grupoId: grupo.id, cicloId: grupo.cicloId))
            } catch {
                self.error = "El alumno se creó, pero no se pudo inscribir: \(sesion.mensaje(de: error))"
                guardando = false
                return
            }
            await alGuardar()
            dismiss()
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        guardando = false
    }
}
