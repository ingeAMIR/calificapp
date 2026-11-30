import SwiftUI

/// Hoja modal (solo coordinador) para dar de alta un profesor y,
/// opcionalmente, asignarle una materia en un grupo.
struct NuevoProfesorView: View {
    let alGuardar: () async -> Void

    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var dismiss

    @State private var nombre = ""
    @State private var email = ""
    @State private var password = ""
    @State private var materiaId = 0   // 0 = sin asignar
    @State private var grupoId = 0
    @State private var guardando = false
    @State private var error: String?

    private var materiasOrdenadas: [Materia] {
        sesion.materias.values.filter(\.activo).sorted { $0.nombre < $1.nombre }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Image(systemName: "person.badge.plus")
                        .font(.system(size: 54))
                        .foregroundStyle(Paleta.primario, Paleta.acento)
                        .padding(.top, 10)

                    CampoTexto(titulo: "Nombre completo", icono: "person", texto: $nombre)
                    CampoTexto(titulo: "Correo", icono: "envelope", texto: $email, teclado: .emailAddress)
                    CampoTexto(titulo: "Contraseña (mín. 12 caracteres)", icono: "lock", texto: $password, esSeguro: true)

                    VStack(spacing: 8) {
                        Text("Asignar clase (opcional)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Paleta.primario)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack {
                            Label("Materia", systemImage: "book")
                                .foregroundStyle(Paleta.primario)
                            Spacer()
                            Picker("Materia", selection: $materiaId) {
                                Text("Ninguna").tag(0)
                                ForEach(materiasOrdenadas) { m in
                                    Text(m.nombre).tag(m.id)
                                }
                            }
                        }
                        HStack {
                            Label("Grupo", systemImage: "square.grid.2x2")
                                .foregroundStyle(Paleta.primario)
                            Spacer()
                            Picker("Grupo", selection: $grupoId) {
                                Text("Ninguno").tag(0)
                                ForEach(sesion.gruposOrdenados) { g in
                                    Text(g.titulo).tag(g.id)
                                }
                            }
                        }
                    }
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 14))

                    if let error {
                        MensajeAviso(texto: error)
                    }

                    BotonPrincipal(titulo: "Registrar profesor", icono: "checkmark", cargando: guardando) {
                        Task { await guardar() }
                    }
                }
                .padding()
            }
            .background(Paleta.fondo)
            .navigationTitle("Nuevo profesor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
        }
    }

    private struct NuevoUsuario: Encodable {
        let nombre: String
        let email: String
        let password: String
        let rol: String
    }

    private struct NuevaAsignacion: Encodable {
        let profesorId: Int
        let grupoId: Int
        let materiaId: Int
    }

    private func guardar() async {
        let n = nombre.trimmingCharacters(in: .whitespaces)
        let e = email.trimmingCharacters(in: .whitespaces).lowercased()
        guard !n.isEmpty, !e.isEmpty else {
            error = "Llena nombre y correo."
            return
        }
        guard e.contains("@"), e.contains(".") else {
            error = "El correo no es válido."
            return
        }
        guard (12...128).contains(password.count) else {
            error = "La contraseña debe tener entre 12 y 128 caracteres."
            return
        }
        guard (materiaId == 0) == (grupoId == 0) else {
            error = "Para asignar una clase elige materia y grupo (o ninguno)."
            return
        }
        guardando = true
        error = nil
        do {
            let profesor: Usuario = try await sesion.api.guardar("usuarios", metodo: "POST",
                cuerpo: NuevoUsuario(nombre: n, email: e, password: password, rol: "PROFESOR"))
            if materiaId != 0 {
                do {
                    let _: Asignacion = try await sesion.api.guardar("asignaciones", metodo: "POST",
                        cuerpo: NuevaAsignacion(profesorId: profesor.id, grupoId: grupoId, materiaId: materiaId))
                } catch {
                    self.error = "El profesor se creó, pero no se pudo asignar la clase: \(sesion.mensaje(de: error))"
                    guardando = false
                    return
                }
            }
            try? await sesion.cargarCatalogos(esCoordinador: true)
            await alGuardar()
            dismiss()
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        guardando = false
    }
}
