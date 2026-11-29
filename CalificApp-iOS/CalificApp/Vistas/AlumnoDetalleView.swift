import SwiftUI
import SwiftData

/// Datos que se mandan a la hoja de captura.
struct CapturaPendiente: Identifiable {
    let periodo: Periodo
    let calificacion: Calificacion?
    var id: Int { periodo.id }
}

/// Detalle de un alumno: calificaciones por periodo en la materia elegida.
struct AlumnoDetalleView: View {
    let item: AlumnoEnCurso

    @Environment(Sesion.self) private var sesion
    @Environment(\.modelContext) private var contexto

    @State private var calificaciones: [Calificacion] = []
    @State private var boleta: Boleta?
    @State private var captura: CapturaPendiente?
    @State private var porEliminar: Calificacion?
    @State private var error: String?

    var body: some View {
        List {
            Section {
                encabezado
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            if let error {
                Section { MensajeAviso(texto: error) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                ForEach(periodos) { periodo in
                    filaPeriodo(periodo)
                }
            } header: {
                Text("Calificaciones de \(item.curso.materia.nombre)")
            } footer: {
                Text(sesion.esCoordinador
                     ? "Toca un periodo para capturar o corregir. Desliza para eliminar."
                     : "Toca un periodo abierto para capturar o modificar la calificación.")
            }

            if let boleta, !boleta.promedios.isEmpty {
                Section("Boleta (todas las materias)") {
                    ForEach(boleta.promedios) { p in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(p.materia)
                                Text("\(p.periodosCapturados) de \(p.periodosEsperados) periodos")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            InsigniaCalificacion(valor: p.promedioFinal ?? p.promedioCapturado, tamano: 38)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Paleta.fondo)
        .navigationTitle(item.alumno.nombre)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await cargar() }
        .task { await cargar() }
        // Flujo modal: captura de calificación
        .sheet(item: $captura) { captura in
            CapturaCalificacionView(item: item, periodo: captura.periodo, existente: captura.calificacion) {
                await cargar()
            }
        }
        .confirmationDialog("¿Eliminar esta calificación?", isPresented: Binding(
            get: { porEliminar != nil },
            set: { if !$0 { porEliminar = nil } }
        ), titleVisibility: .visible, presenting: porEliminar) { c in
            Button("Eliminar", role: .destructive) {
                Task { await eliminar(c) }
            }
        }
    }

    // MARK: Partes de la pantalla

    private var encabezado: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22)
                .fill(Paleta.primario)
            VStack(spacing: 10) {
                AvatarIniciales(iniciales: item.alumno.iniciales, tamano: 70, color: Paleta.acento)
                Text(item.alumno.nombreCompleto)
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                Text("Matrícula \(item.alumno.matricula) · \(item.curso.grupo.titulo)")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
                HStack(spacing: 6) {
                    Text("Promedio")
                        .foregroundStyle(.white.opacity(0.8))
                    Text(promedio?.textoCalificacion ?? "–")
                        .font(.headline)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(promedio == nil ? Color.white.opacity(0.2) : Paleta.paraCalificacion(promedio), in: Capsule())
                        .foregroundStyle(.white)
                }
                .font(.subheadline)
            }
            .padding(.vertical, 22)
        }
    }

    private func filaPeriodo(_ periodo: Periodo) -> some View {
        let calificacion = calificaciones.first { $0.periodoId == periodo.id }
        let bloqueado = !periodo.abierto && !sesion.esCoordinador
        return Button {
            captura = CapturaPendiente(periodo: periodo, calificacion: calificacion)
        } label: {
            HStack(spacing: 12) {
                InsigniaCalificacion(valor: calificacion?.valor)
                VStack(alignment: .leading, spacing: 3) {
                    Text(periodo.nombre)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                    if let obs = calificacion?.observaciones, !obs.isEmpty {
                        Text(obs)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    } else {
                        Text(calificacion == nil ? "Sin capturar" : "Sin observaciones")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Image(systemName: bloqueado ? "lock.fill" : (calificacion == nil ? "plus.circle.fill" : "pencil.circle.fill"))
                    .foregroundStyle(bloqueado ? Color.secondary : Paleta.acento)
                    .font(.title3)
            }
        }
        .disabled(bloqueado)
        .swipeActions {
            if sesion.esCoordinador, let calificacion {
                Button("Eliminar", systemImage: "trash") {
                    porEliminar = calificacion
                }
                .tint(Paleta.alerta)
            }
        }
    }

    // MARK: Datos

    private var periodos: [Periodo] { sesion.periodos(deCiclo: item.curso.grupo.cicloId) }

    private var promedio: Double? {
        guard !calificaciones.isEmpty else { return nil }
        return calificaciones.map(\.valor).reduce(0, +) / Double(calificaciones.count)
    }

    private func cargar() async {
        do {
            try await sesion.recargarPeriodos()
            calificaciones = try await sesion.api.lista("calificaciones", filtros: [
                "inscripcion_id": String(item.inscripcionId),
                "asignacion_id": String(item.curso.asignacion.id)
            ])
            if sesion.esCoordinador {
                boleta = try await sesion.api.obtener("reportes/alumnos/\(item.alumno.id)",
                                                      filtros: ["ciclo_id": String(item.curso.grupo.cicloId)])
            }
            error = nil
        } catch {
            self.error = sesion.mensaje(de: error)
        }
    }

    private func eliminar(_ c: Calificacion) async {
        do {
            try await sesion.api.eliminar("calificaciones/\(c.id)", filtros: ["version": String(c.version)])
            if let usuario = sesion.usuario {
                contexto.insert(RegistroCaptura(alumno: item.alumno.nombreCompleto, materia: item.curso.materia.nombre,
                                                grupo: item.curso.grupo.titulo, periodo: c.periodoNombre,
                                                valor: c.valor, accion: "Eliminación", propietarioId: usuario.id))
                try? contexto.save()
            }
            await cargar()
        } catch let e as APIError where e.status == 409 {
            error = "La calificación cambió en otro dispositivo. Se recargaron los datos."
            await cargar()
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        porEliminar = nil
    }
}
