import Foundation

// MARK: - Modelos que llegan de la API REST (JSON)
// El JSON usa snake_case (ej. "grupo_id"); el decoder lo convierte a camelCase (grupoId).

struct Usuario: Codable, Identifiable, Hashable {
    let id: Int
    let nombre: String
    let email: String
    let rol: String
    var activo: Bool?

    var esCoordinador: Bool { rol == "COORDINADOR" }
    var rolLegible: String { esCoordinador ? "Coordinación" : "Profesor" }
}

struct RespuestaLogin: Decodable {
    let token: String
    let usuario: Usuario
}

/// Todas las listas de la API vienen paginadas con esta forma.
struct Pagina<T: Decodable>: Decodable {
    let datos: [T]
    let total: Int
    let limit: Int
    let offset: Int
}

struct Grupo: Decodable, Identifiable, Hashable {
    let id: Int
    let cicloId: Int
    let grado: Int
    let nombre: String
    let activo: Bool

    var titulo: String { "\(grado)° \(nombre)" }
}

struct Materia: Decodable, Identifiable, Hashable {
    let id: Int
    let nombre: String
    let activo: Bool
}

struct Periodo: Decodable, Identifiable, Hashable {
    let id: Int
    let cicloId: Int
    let nombre: String
    let numero: Int
    let abierto: Bool
    let activo: Bool
}

struct Alumno: Decodable, Identifiable, Hashable {
    let id: Int
    let matricula: String
    let nombre: String
    let apellidos: String
    let activo: Bool

    var nombreCompleto: String { "\(nombre) \(apellidos)" }
    var iniciales: String {
        let a = nombre.first.map(String.init) ?? ""
        let b = apellidos.first.map(String.init) ?? ""
        return (a + b).uppercased()
    }
}

struct Inscripcion: Decodable, Identifiable, Hashable {
    let id: Int
    let alumnoId: Int
    let grupoId: Int
    let cicloId: Int
    let activo: Bool
}

struct Asignacion: Decodable, Identifiable, Hashable {
    let id: Int
    let profesorId: Int
    let grupoId: Int
    let materiaId: Int
    let activo: Bool
}

struct Calificacion: Decodable, Identifiable, Hashable {
    let id: Int
    let inscripcionId: Int
    let asignacionId: Int
    let periodoId: Int
    let valor: Double
    let observaciones: String?
    let version: Int
    let actualizadoEn: String?
    let alumnoNombre: String
    let apellidos: String
    let materiaNombre: String
    let periodoNombre: String
}

struct Resumen: Decodable {
    let alumnosActivos: Int
    let profesoresActivos: Int
    let gruposActivos: Int
    let calificacionesCapturadas: Int
}

/// Boleta completa de un alumno (solo coordinador).
struct Boleta: Decodable {
    let promedios: [PromedioMateria]
}

struct PromedioMateria: Decodable, Identifiable {
    let materiaId: Int
    let materia: String
    let promedioCapturado: Double?
    let periodosCapturados: Int
    let periodosEsperados: Int
    let promedioFinal: Double?

    var id: Int { materiaId }
}

// MARK: - Modelos propios de la app (para navegar entre pantallas)

/// Un "curso" = una materia impartida en un grupo (una asignación de la API).
struct Curso: Identifiable, Hashable {
    let asignacion: Asignacion
    let grupo: Grupo
    let materia: Materia
    var profesor: String?

    var id: Int { asignacion.id }
}

/// Un alumno dentro de un curso. Se usa para abrir la pantalla de detalle.
struct AlumnoEnCurso: Identifiable, Hashable {
    let curso: Curso
    let alumno: Alumno
    let inscripcionId: Int

    var id: Int { inscripcionId }
}

// MARK: - Utilidades

extension Double {
    /// 8.0 -> "8", 8.75 -> "8.75"
    var textoCalificacion: String {
        formatted(.number.precision(.fractionLength(0...2)))
    }
}

struct Ciclo: Decodable, Identifiable, Hashable {
    let id: Int
    let nombre: String
    let fechaInicio: String
    let fechaFin: String
    let activo: Bool
}

struct RegistroAuditoria: Decodable, Identifiable {
    let id: Int
    let usuarioId: Int
    let accion: String
    let recurso: String
    let registroId: Int
    let fecha: String?
}

struct PaginaAuditoria: Decodable {
    let datos: [RegistroAuditoria]
    let total: Int
}

struct MensajeAPI: Decodable { let mensaje: String? }
