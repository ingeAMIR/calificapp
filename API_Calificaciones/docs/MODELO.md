# Modelo de MySQL

```mermaid
erDiagram
    USUARIOS ||--o{ SESIONES : autentica
    USUARIOS ||--o{ ASIGNACIONES : imparte
    CICLOS ||--o{ GRUPOS : organiza
    CICLOS ||--o{ PERIODOS : divide
    ALUMNOS ||--o{ INSCRIPCIONES : cursa
    GRUPOS ||--o{ INSCRIPCIONES : contiene
    GRUPOS ||--o{ ASIGNACIONES : recibe
    MATERIAS ||--o{ ASIGNACIONES : corresponde
    INSCRIPCIONES ||--o{ CALIFICACIONES : obtiene
    ASIGNACIONES ||--o{ CALIFICACIONES : evalua
    PERIODOS ||--o{ CALIFICACIONES : agrupa
    USUARIOS ||--o{ AUDITORIA : realiza
```

`asignaciones` representa «profesor de Matemáticas, grupo 2.º A, ciclo 2026–2027». El mismo profesor tiene tres asignaciones para los tres grados. El grupo determina su ciclo. Una combinación grupo/materia tiene un profesor asignado; cambiar `profesor_id` reasigna la clase conservando las capturas y sus autores originales.

`inscripciones` vincula alumno, grupo y ciclo, con una única inscripción del alumno por ciclo. La clave foránea compuesta garantiza que ese grupo pertenezca a ese ciclo. Una inscripción no se cambia de grupo: así no se convierten notas históricas de un grupo en notas de otro.

`calificaciones` usa claves foráneas compuestas para que inscripción y asignación coincidan en grupo. La API valida dentro de la transacción que el periodo coincida en ciclo. También valida estado activo, propiedad de la asignación y cierre del periodo.

`version` protege las capturas frente a ediciones simultáneas. La transacción bloquea la captura, compara la versión, actualiza e inserta la auditoría antes de confirmar. Una falla revierte ambos cambios. Los catálogos no tienen control optimista de versión; sus cambios administrativos quedan auditados.

`auditoria` almacena snapshots JSON sin contraseñas ni tokens. Su `usuario_id` es un identificador histórico sin borrado en cascada. Los borrados de catálogos son lógicos.

Las tablas se crean con InnoDB, claves únicas, restricciones y UTF-8 completo (`utf8mb4`). `schema.sql` es la versión inicial; `CREATE TABLE IF NOT EXISTS` permite reiniciar, pero **no migra columnas de versiones futuras**. Cambios futuros requieren scripts de migración versionados.
