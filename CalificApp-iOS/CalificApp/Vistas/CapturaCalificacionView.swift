import SwiftUI
import SwiftData

/// Hoja modal para capturar o modificar una calificación.
struct CapturaCalificacionView: View {
    let item: AlumnoEnCurso
    let periodo: Periodo
    let alGuardar: () async -> Void

    @Environment(Sesion.self) private var sesion
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    @State private var existente: Calificacion?
    @State private var textoValor: String
    @State private var observaciones: String
    @State private var guardando = false
    @State private var error: String?

    init(item: AlumnoEnCurso, periodo: Periodo, existente: Calificacion?, alGuardar: @escaping () async -> Void) {
        self.item = item
        self.periodo = periodo
        self.alGuardar = alGuardar
        _existente = State(initialValue: existente)
        _textoValor = State(initialValue: existente?.valor.textoCalificacion ?? "")
        _observaciones = State(initialValue: existente?.observaciones ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        AvatarIniciales(iniciales: item.alumno.iniciales)
                        VStack(alignment: .leading) {
                            Text(item.alumno.nombreCompleto).font(.headline)
                            Text("\(item.curso.materia.nombre) · \(periodo.nombre)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    HStack(spacing: 16) {
                        InsigniaCalificacion(valor: valor, tamano: 64)
                        VStack(alignment: .leading, spacing: 8) {
                            TextField("0 a 10", text: $textoValor)
                                .keyboardType(.decimalPad)
                                .font(.title2.bold())
                            Stepper("Ajustar", value: valorStepper, in: 0...10, step: 0.5)
                                .labelsHidden()
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Calificación")
                } footer: {
                    Text("Escribe un valor de 0 a 10 (hasta dos decimales). 6 o más es aprobatoria.")
                }

                Section("Observaciones (opcional)") {
                    TextField("Comentarios para el alumno", text: $observaciones, axis: .vertical)
                        .lineLimit(3...6)
                    Text("\(observaciones.count)/500")
                        .font(.caption)
                        .foregroundStyle(observaciones.count > 500 ? Paleta.alerta : .secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                if !periodo.abierto {
                    Section {
                        MensajeAviso(texto: "Este periodo está cerrado. Como coordinador puedes corregirlo.",
                                     color: Paleta.acento, icono: "lock.fill")
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                if let error {
                    Section { MensajeAviso(texto: error) }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section {
                    BotonPrincipal(titulo: existente == nil ? "Guardar calificación" : "Guardar cambios",
                                   icono: "checkmark.circle.fill", color: Paleta.exito, cargando: guardando) {
                        Task { await guardar() }
                    }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            .navigationTitle(existente == nil ? "Capturar" : "Modificar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
        }
        .interactiveDismissDisabled(guardando)
    }

    // MARK: Valor

    /// Valor escrito convertido a número (acepta coma o punto).
    private var valor: Double? {
        Double(textoValor.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    private var valorStepper: Binding<Double> {
        Binding(
            get: { valor ?? 0 },
            set: { textoValor = $0.textoCalificacion }
        )
    }

    // MARK: Guardar

    private struct NuevaCalificacion: Encodable {
        let inscripcionId: Int
        let asignacionId: Int
        let periodoId: Int
        let valor: Double
        let observaciones: String
    }

    private struct CambioCalificacion: Encodable {
        let valor: Double
        let observaciones: String
        let version: Int
    }

    private func guardar() async {
        guard let valor, (0...10).contains(valor) else {
            error = "La calificación debe ser un número entre 0 y 10."
            return
        }
        let obs = observaciones.trimmingCharacters(in: .whitespacesAndNewlines)
        guard obs.count <= 500 else {
            error = "Las observaciones no pueden pasar de 500 caracteres."
            return
        }
        let redondeado = (valor * 100).rounded() / 100
        let eraNueva = existente == nil

        guardando = true
        error = nil
        do {
            if let existente {
                let _: Calificacion = try await sesion.api.guardar("calificaciones/\(existente.id)", metodo: "PUT",
                    cuerpo: CambioCalificacion(valor: redondeado, observaciones: obs, version: existente.version))
            } else {
                let _: Calificacion = try await sesion.api.guardar("calificaciones", metodo: "POST",
                    cuerpo: NuevaCalificacion(inscripcionId: item.inscripcionId, asignacionId: item.curso.asignacion.id,
                                              periodoId: periodo.id, valor: redondeado, observaciones: obs))
            }
            registrarEnHistorial(valor: redondeado, eraNueva: eraNueva)
            await alGuardar()
            dismiss()
        } catch let e as APIError where e.status == 409 {
            // Conflicto: alguien más la modificó o ya existe. No se reintenta solo.
            await recargar()
            error = "Otra persona modificó esta calificación. Valor actual: \(existente?.valor.textoCalificacion ?? "–"). Revisa y vuelve a guardar."
        } catch {
            self.error = sesion.mensaje(de: error)
            if sesion.usuario == nil { dismiss() }
        }
        guardando = false
    }

    /// Vuelve a pedir la calificación actual al servidor (tras un conflicto).
    private func recargar() async {
        let lista: [Calificacion]? = try? await sesion.api.lista("calificaciones", filtros: [
            "inscripcion_id": String(item.inscripcionId),
            "asignacion_id": String(item.curso.asignacion.id),
            "periodo_id": String(periodo.id)
        ])
        existente = lista?.first
    }

    /// Guarda la captura en el historial local (SwiftData).
    private func registrarEnHistorial(valor: Double, eraNueva: Bool) {
        guard let usuario = sesion.usuario else { return }
        contexto.insert(RegistroCaptura(
            alumno: item.alumno.nombreCompleto,
            materia: item.curso.materia.nombre,
            grupo: item.curso.grupo.titulo,
            periodo: periodo.nombre,
            valor: valor,
            accion: eraNueva ? "Captura" : "Modificación",
            propietarioId: usuario.id))
        try? contexto.save()
    }
}
