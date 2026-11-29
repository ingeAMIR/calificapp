import Foundation
import SwiftData

// MARK: - Modelos de SwiftData (almacenamiento local en el iPhone)
// La API es la fuente de verdad. SwiftData guarda:
//  1. Una copia de los cursos del usuario para verlos aunque no haya conexión.
//  2. Un historial de las capturas hechas desde este dispositivo.

@Model
final class CursoGuardado {
    var asignacionId: Int
    var profesorId: Int
    var grupoId: Int
    var cicloId: Int
    var grado: Int
    var grupoNombre: String
    var materiaId: Int
    var materiaNombre: String
    var profesorNombre: String?
    /// Usuario dueño de esta copia; así otro profesor no ve los datos.
    var propietarioId: Int
    var guardadoEn: Date

    init(curso: Curso, propietarioId: Int) {
        asignacionId = curso.asignacion.id
        profesorId = curso.asignacion.profesorId
        grupoId = curso.grupo.id
        cicloId = curso.grupo.cicloId
        grado = curso.grupo.grado
        grupoNombre = curso.grupo.nombre
        materiaId = curso.materia.id
        materiaNombre = curso.materia.nombre
        profesorNombre = curso.profesor
        self.propietarioId = propietarioId
        guardadoEn = .now
    }

    /// Convierte la copia local de nuevo en un `Curso` para la interfaz.
    var curso: Curso {
        Curso(
            asignacion: Asignacion(id: asignacionId, profesorId: profesorId, grupoId: grupoId, materiaId: materiaId, activo: true),
            grupo: Grupo(id: grupoId, cicloId: cicloId, grado: grado, nombre: grupoNombre, activo: true),
            materia: Materia(id: materiaId, nombre: materiaNombre, activo: true),
            profesor: profesorNombre
        )
    }
}

@Model
final class RegistroCaptura {
    var fecha: Date
    var alumno: String
    var materia: String
    var grupo: String
    var periodo: String
    var valor: Double
    /// "Captura", "Modificación" o "Eliminación"
    var accion: String
    var propietarioId: Int

    init(alumno: String, materia: String, grupo: String, periodo: String, valor: Double, accion: String, propietarioId: Int) {
        fecha = .now
        self.alumno = alumno
        self.materia = materia
        self.grupo = grupo
        self.periodo = periodo
        self.valor = valor
        self.accion = accion
        self.propietarioId = propietarioId
    }
}
