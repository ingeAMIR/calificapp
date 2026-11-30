import SwiftUI
import SwiftData

/// Pantallas extra a las que se llega desde el menú de inicio.
enum PantallaMenu: Hashable {
    case historial
    case periodos
    case materias
    case profesores
    case grupos
    case ciclos
    case auditoria
}

/// Pantalla principal: lista de cursos del usuario.
struct InicioView: View {
    @Environment(Sesion.self) private var sesion
    @Environment(\.modelContext) private var contexto
    @Query private var cursosGuardados: [CursoGuardado]

    @State private var ruta = NavigationPath()
    @State private var mostrarCambioPassword = false
    @State private var cursos: [Curso] = []
    @State private var resumen: Resumen?
    @State private var gradoFiltro = 0          // 0 = todos los grados
    @State private var cargando = false
    @State private var error: String?
    @State private var usandoCopiaLocal = false

    var body: some View {
        NavigationStack(path: $ruta) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    encabezado

                    if let error {
                        MensajeAviso(texto: error)
                    }
                    if usandoCopiaLocal {
                        MensajeAviso(texto: "Sin conexión: mostrando la última copia guardada en el iPhone.",
                                     color: Paleta.acento, icono: "icloud.slash")
                    }

                    if let resumen {
                        tarjetasResumen(resumen)
                    }

                    seccionCursos
                }
                .padding()
            }
            .background(Paleta.fondo)
            .navigationTitle("Inicio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { menu }
            .sheet(isPresented: $mostrarCambioPassword) { CambiarPasswordView() }
            .refreshable { await cargar() }
            .task { await cargar() }
            // Navegación: curso -> alumnos -> detalle del alumno
            .navigationDestination(for: Curso.self) { curso in
                AlumnosGrupoView(curso: curso)
            }
            .navigationDestination(for: AlumnoEnCurso.self) { item in
                AlumnoDetalleView(item: item)
            }
            .navigationDestination(for: PantallaMenu.self) { pantalla in
                switch pantalla {
                case .historial: HistorialView()
                case .periodos: PeriodosView()
                case .materias: MateriasView()
                case .profesores: ProfesoresView()
                case .grupos: GruposView()
                case .ciclos: CiclosView()
                case .auditoria: AuditoriaView()
                }
            }
        }
    }

    // MARK: Partes de la pantalla

    private var encabezado: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 22)
                .fill(Paleta.primario)
            Circle()
                .fill(Paleta.acento.opacity(0.25))
                .frame(width: 140)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .offset(x: 40, y: -40)
            HStack(spacing: 14) {
                AvatarIniciales(iniciales: iniciales, tamano: 52, color: Paleta.acento)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hola,")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                    Text(sesion.usuario?.nombre ?? "")
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                    Text(sesion.usuario?.rolLegible ?? "")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.white.opacity(0.15), in: Capsule())
                        .foregroundStyle(Paleta.acento)
                }
            }
            .padding(18)
        }
        .frame(height: 120)
        .clipShape(RoundedRectangle(cornerRadius: 22))
    }

    private func tarjetasResumen(_ r: Resumen) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Resumen escolar")
                .font(.headline)
                .foregroundStyle(Paleta.primario)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                TarjetaDato(titulo: "Alumnos activos", valor: "\(r.alumnosActivos)", icono: "person.3.fill")
                TarjetaDato(titulo: "Profesores", valor: "\(r.profesoresActivos)", icono: "person.crop.rectangle.stack", color: Paleta.acento)
                TarjetaDato(titulo: "Grupos", valor: "\(r.gruposActivos)", icono: "square.grid.2x2.fill")
                TarjetaDato(titulo: "Calificaciones", valor: "\(r.calificacionesCapturadas)", icono: "checkmark.seal.fill", color: Paleta.exito)
            }
        }
    }

    private var seccionCursos: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(sesion.esCoordinador ? "Todas las clases" : "Mis clases")
                    .font(.headline)
                    .foregroundStyle(Paleta.primario)
                Spacer()
                Text("\(cursosFiltrados.count)")
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Paleta.acento.opacity(0.2), in: Capsule())
                    .foregroundStyle(Paleta.primario)
            }

            if grados.count > 1 {
                Picker("Grado", selection: $gradoFiltro) {
                    Text("Todos").tag(0)
                    ForEach(grados, id: \.self) { grado in
                        Text("\(grado)°").tag(grado)
                    }
                }
                .pickerStyle(.segmented)
            }

            if cargando && cursos.isEmpty {
                ProgressView("Cargando clases…")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 30)
            } else if cursosFiltrados.isEmpty {
                ContentUnavailableView("Sin clases", systemImage: "tray",
                                       description: Text("No tienes materias asignadas."))
            } else {
                ForEach(cursosFiltrados) { curso in
                    NavigationLink(value: curso) {
                        TarjetaCurso(curso: curso)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ToolbarContentBuilder
    private var menu: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button {
                    ruta.append(PantallaMenu.historial)
                } label: {
                    Label("Historial de capturas", systemImage: "clock.arrow.circlepath")
                }
                if sesion.esCoordinador {
                    Button {
                        ruta.append(PantallaMenu.periodos)
                    } label: {
                        Label("Periodos", systemImage: "calendar")
                    }
                    Button {
                        ruta.append(PantallaMenu.profesores)
                    } label: {
                        Label("Profesores", systemImage: "person.2")
                    }
                    Button {
                        ruta.append(PantallaMenu.grupos)
                    } label: {
                        Label("Grupos", systemImage: "square.grid.2x2")
                    }
                    Button {
                        ruta.append(PantallaMenu.materias)
                    } label: {
                        Label("Materias", systemImage: "book.closed")
                    }
                    Button {
                        ruta.append(PantallaMenu.ciclos)
                    } label: {
                        Label("Ciclos escolares", systemImage: "calendar.badge.clock")
                    }
                    Button {
                        ruta.append(PantallaMenu.auditoria)
                    } label: {
                        Label("Auditoría", systemImage: "list.bullet.rectangle")
                    }
                }
                Divider()
                Button {
                    mostrarCambioPassword = true
                } label: {
                    Label("Cambiar contraseña", systemImage: "key")
                }
                Button(role: .destructive) {
                    Task { await sesion.cerrarSesion() }
                } label: {
                    Label("Cerrar sesión", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } label: {
                Image(systemName: "line.3.horizontal.circle.fill")
                    .font(.title3)
            }
        }
    }

    // MARK: Datos

    private var iniciales: String {
        // Se omiten palabras cortas como "de", "la" o "del" para que
        // "Profesor de Matemáticas" quede como "PM".
        let conectores = ["de", "del", "la", "las", "los", "y"]
        let partes = (sesion.usuario?.nombre ?? "")
            .split(separator: " ")
            .filter { !conectores.contains($0.lowercased()) }
        return partes.prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
    }

    private var grados: [Int] {
        Array(Set(cursos.map(\.grupo.grado))).sorted()
    }

    private var cursosFiltrados: [Curso] {
        gradoFiltro == 0 ? cursos : cursos.filter { $0.grupo.grado == gradoFiltro }
    }

    private func cargar() async {
        guard let usuario = sesion.usuario else { return }
        cargando = true
        do {
            cursos = try await sesion.cargarCursos()
            if usuario.esCoordinador {
                resumen = try await sesion.api.obtener("reportes/resumen")
            }
            error = nil
            usandoCopiaLocal = false
            guardarCopiaLocal(propietarioId: usuario.id)
        } catch {
            self.error = sesion.mensaje(de: error)
            // Si no hay conexión, usamos lo guardado con SwiftData.
            if cursos.isEmpty {
                let copia = cursosGuardados.filter { $0.propietarioId == usuario.id }.map(\.curso)
                if !copia.isEmpty {
                    cursos = copia.sorted { ($0.grupo.grado, $0.materia.nombre) < ($1.grupo.grado, $1.materia.nombre) }
                    usandoCopiaLocal = true
                    self.error = nil
                }
            }
        }
        cargando = false
    }

    /// Reemplaza la copia local de los cursos del usuario.
    private func guardarCopiaLocal(propietarioId: Int) {
        for guardado in cursosGuardados where guardado.propietarioId == propietarioId {
            contexto.delete(guardado)
        }
        for curso in cursos {
            contexto.insert(CursoGuardado(curso: curso, propietarioId: propietarioId))
        }
        try? contexto.save()
    }
}
