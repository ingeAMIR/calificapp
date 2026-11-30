import Foundation
import Observation

/// Estado global de la app: usuario conectado y catálogos (grupos, materias, periodos).
/// Se comparte con todas las vistas usando `.environment(sesion)`.
@MainActor
@Observable
final class Sesion {
    /// API publicada por el equipo en Northflank (HTTPS + MySQL en la nube).
    static let urlPorDefecto = "https://p01--api-calificaciones--89t4fvxgmn9x.code.run/API_Calificaciones/api"
    /// Respaldo: el mismo backend corriendo en la Mac con BackendMac/iniciar.sh.
    static let urlLocal = "http://localhost:8081/API_Calificaciones/api"
    static let claveURL = "servidorURL"

    var usuario: Usuario?
    var grupos: [Int: Grupo] = [:]
    var materias: [Int: Materia] = [:]
    var periodos: [Periodo] = []
    var profesores: [Int: String] = [:]

    let api: APIClient

    init() {
        api = APIClient(baseURL: URL(string: Sesion.urlPorDefecto)!)
    }

    var esCoordinador: Bool { usuario?.esCoordinador ?? false }

    /// Dirección guardada en la pantalla de servidor (o la de por defecto).
    static var urlGuardada: String {
        UserDefaults.standard.string(forKey: claveURL) ?? urlPorDefecto
    }

    // MARK: Sesión

    func iniciarSesion(email: String, password: String) async throws {
        guard let url = URL(string: Sesion.urlGuardada) else { throw APIError.direccionInvalida }
        api.baseURL = url
        let respuesta = try await api.login(email: email, password: password)
        do {
            try await cargarCatalogos(esCoordinador: respuesta.usuario.esCoordinador)
        } catch {
            await api.logout()
            throw error
        }
        usuario = respuesta.usuario
    }

    func cerrarSesion() async {
        await api.logout()
        limpiar()
    }

    /// Se llama cuando la API responde 401 (token vencido).
    func expirar() {
        api.olvidarToken()
        limpiar()
    }

    private func limpiar() {
        usuario = nil
        grupos = [:]
        materias = [:]
        periodos = []
        profesores = [:]
    }

    /// Convierte un error en texto para mostrar. Si es 401, regresa al login.
    func mensaje(de error: Error) -> String {
        if (error as? APIError)?.status == 401 { expirar() }
        return error.localizedDescription
    }

    // MARK: Catálogos

    func cargarCatalogos(esCoordinador: Bool) async throws {
        let listaGrupos: [Grupo] = try await api.lista("grupos")
        let listaMaterias: [Materia] = try await api.lista("materias")
        let listaPeriodos: [Periodo] = try await api.lista("periodos", filtros: ["activo": "true"])
        grupos = Dictionary(uniqueKeysWithValues: listaGrupos.map { ($0.id, $0) })
        materias = Dictionary(uniqueKeysWithValues: listaMaterias.map { ($0.id, $0) })
        periodos = listaPeriodos.sorted { $0.numero < $1.numero }

        if esCoordinador {
            let usuarios: [Usuario] = try await api.lista("usuarios", filtros: ["rol": "PROFESOR"])
            profesores = Dictionary(uniqueKeysWithValues: usuarios.filter { $0.activo != false }.map { ($0.id, $0.nombre) })
        }
    }

    func recargarPeriodos() async throws {
        let lista: [Periodo] = try await api.lista("periodos", filtros: ["activo": "true"])
        periodos = lista.sorted { $0.numero < $1.numero }
    }

    /// Cursos (asignaciones activas) visibles para el usuario.
    /// El servidor ya filtra: el profesor solo recibe las suyas.
    func cargarCursos() async throws -> [Curso] {
        let asignaciones: [Asignacion] = try await api.lista("asignaciones", filtros: ["activo": "true"])
        return asignaciones.compactMap { a in
            guard let grupo = grupos[a.grupoId], grupo.activo,
                  let materia = materias[a.materiaId], materia.activo else { return nil }
            return Curso(asignacion: a, grupo: grupo, materia: materia, profesor: profesores[a.profesorId])
        }
        .sorted { ($0.grupo.grado, $0.materia.nombre) < ($1.grupo.grado, $1.materia.nombre) }
    }

    /// Alumnos inscritos en el grupo de un curso.
    func cargarAlumnos(de curso: Curso) async throws -> [AlumnoEnCurso] {
        let inscripciones: [Inscripcion] = try await api.lista("inscripciones", filtros: ["grupo_id": String(curso.grupo.id), "activo": "true"])
        let alumnos: [Alumno] = try await api.lista("alumnos", filtros: ["activo": "true"])
        let porId = Dictionary(uniqueKeysWithValues: alumnos.map { ($0.id, $0) })
        return inscripciones.compactMap { i in
            guard let alumno = porId[i.alumnoId] else { return nil }
            return AlumnoEnCurso(curso: curso, alumno: alumno, inscripcionId: i.id)
        }
        .sorted { $0.alumno.apellidos < $1.alumno.apellidos }
    }

    func periodos(deCiclo cicloId: Int) -> [Periodo] {
        periodos.filter { $0.cicloId == cicloId }
    }

    var gruposOrdenados: [Grupo] {
        grupos.values.filter(\.activo).sorted { ($0.grado, $0.nombre) < ($1.grado, $1.nombre) }
    }
}
