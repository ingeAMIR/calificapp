import SwiftUI

/// Lista de alumnos de un curso con su calificación del periodo elegido.
struct AlumnosGrupoView: View {
    let curso: Curso

    @Environment(Sesion.self) private var sesion

    @State private var alumnos: [AlumnoEnCurso] = []
    @State private var calificaciones: [Calificacion] = []
    @State private var periodoId: Int?
    @State private var soloPendientes = false
    @State private var busqueda = ""
    @State private var cargando = false
    @State private var error: String?
    @State private var mostrarNuevoAlumno = false
    @State private var alumnoPorBaja: AlumnoEnCurso?
    @State private var alumnoPorEditar: AlumnoEnCurso?

    var body: some View {
        List {
            Section {
                if periodos.isEmpty {
                    Text("No hay periodos activos.")
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Periodo", selection: $periodoId) {
                        ForEach(periodos) { periodo in
                            Text(periodo.nombre + (periodo.abierto ? "" : " (cerrado)"))
                                .tag(Optional(periodo.id))
                        }
                    }
                }
                // Botón en lugar de Toggle: el Toggle dentro de List no respondía al toque en el simulador.
                Button {
                    soloPendientes.toggle()
                } label: {
                    HStack {
                        Text("Solo pendientes de capturar")
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: soloPendientes ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(soloPendientes ? Paleta.acento : Color.secondary)
                    }
                    .contentShape(Rectangle())
                }
            }

            Section {
                HStack(spacing: 10) {
                    TarjetaDato(titulo: "Alumnos", valor: "\(alumnos.count)", icono: "person.3.fill")
                    TarjetaDato(titulo: "Capturadas", valor: "\(delPeriodo.count)", icono: "checkmark.circle.fill", color: Paleta.exito)
                    TarjetaDato(titulo: "Promedio", valor: promedio?.textoCalificacion ?? "–", icono: "chart.bar.fill", color: Paleta.acento)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if let error {
                Section { MensajeAviso(texto: error) }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }

            Section {
                if cargando && alumnos.isEmpty {
                    ProgressView().frame(maxWidth: .infinity)
                } else if alumnosFiltrados.isEmpty {
                    Text(soloPendientes ? "Todos tienen calificación en este periodo." : "No hay alumnos.")
                        .foregroundStyle(.secondary)
                }
                ForEach(alumnosFiltrados) { item in
                    NavigationLink(value: item) {
                        filaAlumno(item)
                    }
                    .swipeActions {
                        if sesion.esCoordinador {
                            Button("Dar de baja", systemImage: "person.fill.xmark") {
                                alumnoPorBaja = item
                            }
                            .tint(Paleta.alerta)
                            Button("Editar", systemImage: "pencil") {
                                alumnoPorEditar = item
                            }
                            .tint(Paleta.primario)
                        }
                    }
                }
            } header: {
                Text("Alumnos")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Paleta.fondo)
        .navigationTitle("\(curso.materia.nombre) · \(curso.grupo.titulo)")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $busqueda, prompt: "Buscar alumno o matrícula")
        .refreshable { await cargar() }
        .task { await cargar() }
        .toolbar {
            if sesion.esCoordinador {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        mostrarNuevoAlumno = true
                    } label: {
                        Image(systemName: "person.badge.plus")
                    }
                    .accessibilityLabel("Nuevo alumno")
                }
            }
        }
        .sheet(isPresented: $mostrarNuevoAlumno) {
            NuevoAlumnoView(grupoInicial: curso.grupo) {
                await cargar()
            }
        }
        .sheet(item: $alumnoPorEditar) { item in
            EditarAlumnoView(item: item) { await cargar() }
        }
        .confirmationDialog("¿Dar de baja a este alumno?", isPresented: Binding(
            get: { alumnoPorBaja != nil },
            set: { if !$0 { alumnoPorBaja = nil } }
        ), titleVisibility: .visible, presenting: alumnoPorBaja) { item in
            Button("Dar de baja", role: .destructive) {
                Task { await darDeBaja(item) }
            }
        } message: { item in
            Text("\(item.alumno.nombreCompleto) dejará de aparecer en las listas. Sus calificaciones se conservan.")
        }
    }

    private func filaAlumno(_ item: AlumnoEnCurso) -> some View {
        HStack(spacing: 12) {
            AvatarIniciales(iniciales: item.alumno.iniciales)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.alumno.nombreCompleto)
                    .font(.body.weight(.medium))
                Text(item.alumno.matricula)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            InsigniaCalificacion(valor: calificacion(de: item)?.valor, tamano: 40)
        }
        .padding(.vertical, 2)
    }

    // MARK: Datos

    private var periodos: [Periodo] { sesion.periodos(deCiclo: curso.grupo.cicloId) }

    private var delPeriodo: [Calificacion] {
        calificaciones.filter { $0.periodoId == periodoId }
    }

    private var promedio: Double? {
        guard !delPeriodo.isEmpty else { return nil }
        return delPeriodo.map(\.valor).reduce(0, +) / Double(delPeriodo.count)
    }

    private func calificacion(de item: AlumnoEnCurso) -> Calificacion? {
        delPeriodo.first { $0.inscripcionId == item.inscripcionId }
    }

    private var alumnosFiltrados: [AlumnoEnCurso] {
        alumnos.filter { item in
            let coincide = busqueda.isEmpty
                || item.alumno.nombreCompleto.localizedCaseInsensitiveContains(busqueda)
                || item.alumno.matricula.localizedCaseInsensitiveContains(busqueda)
            let pendiente = !soloPendientes || calificacion(de: item) == nil
            return coincide && pendiente
        }
    }

    private func cargar() async {
        // Los periodos pueden abrirse o cerrarse mientras la app está abierta.
        try? await sesion.recargarPeriodos()
        if periodoId == nil {
            periodoId = (periodos.first(where: \.abierto) ?? periodos.first)?.id
        }
        cargando = true
        do {
            alumnos = try await sesion.cargarAlumnos(de: curso)
            calificaciones = try await sesion.api.lista("calificaciones", filtros: ["asignacion_id": String(curso.asignacion.id)])
            error = nil
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        cargando = false
    }

    private func darDeBaja(_ item: AlumnoEnCurso) async {
        do {
            try await sesion.api.eliminar("alumnos/\(item.alumno.id)")
            await cargar()
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        alumnoPorBaja = nil
    }
}
