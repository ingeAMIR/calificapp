package org.lasalle.calificaciones;

import java.sql.*;
import java.nio.charset.StandardCharsets;
import java.util.*;

/** Inicialización explícita: esquema sin datos de alumnos; demo solo si SEED_DEMO=true. */
public final class Bootstrap {
    public static void initialize() throws Exception {
        try(Connection c=Db.open()) {
            // Lock de MySQL impide carreras durante despliegues de más de una instancia.
            if(Db.id(Db.one(c,"SELECT GET_LOCK(CONCAT(DATABASE(),':schema'),30) acquired"),"acquired")!=1) throw new IllegalStateException("No se obtuvo bloqueo de inicialización");
            try {
                String sql;
                try(var in=Bootstrap.class.getResourceAsStream("/schema.sql")) {
                    if(in==null) throw new IllegalStateException("Falta schema.sql");
                    sql=new String(in.readAllBytes(),StandardCharsets.UTF_8);
                }
                for(String statement:sql.split(";")) if(!statement.isBlank()) Db.exec(c,statement);
                c.setAutoCommit(false);
                try {
                    long users=Db.id(Db.one(c,"SELECT COUNT(*) n FROM usuarios"),"n");
                    if(users==0) {
                        String email=Config.required("BOOTSTRAP_EMAIL").toLowerCase(Locale.ROOT);
                        String pass=Passwords.validate(Config.required("BOOTSTRAP_PASSWORD"));
                        Db.exec(c,"INSERT INTO usuarios(nombre,email,password_hash,rol) VALUES(?,?,?,'COORDINADOR')",Config.get("BOOTSTRAP_NAME","Coordinación"),email,Passwords.hash(pass));
                        if(Config.get("SEED_DEMO","false").equals("true")) seed(c);
                    }
                    c.commit();
                } catch(Exception e) { c.rollback();throw e; }
            } finally { Db.one(c,"SELECT RELEASE_LOCK(CONCAT(DATABASE(),':schema')) released"); }
        }
    }
    private static void seed(Connection c) throws SQLException {
        String hash=Passwords.hash(Passwords.validate(Config.required("DEMO_PASSWORD")));
        long math=Db.insert(c,"INSERT INTO usuarios(nombre,email,password_hash,rol) VALUES('Profesor de Matemáticas','mate@demo.escuela',?,'PROFESOR')",hash);
        long spanish=Db.insert(c,"INSERT INTO usuarios(nombre,email,password_hash,rol) VALUES('Profesora de Español','espanol@demo.escuela',?,'PROFESOR')",hash);
        long cycle=Db.insert(c,"INSERT INTO ciclos(nombre,fecha_inicio,fecha_fin) VALUES('2026-2027','2026-08-24','2027-07-16')");
        long subjectMath=Db.insert(c,"INSERT INTO materias(nombre) VALUES('Matemáticas')");
        long subjectSpanish=Db.insert(c,"INSERT INTO materias(nombre) VALUES('Español')");
        long firstPeriod=0;
        for(int p=1;p<=3;p++) { long pid=Db.insert(c,"INSERT INTO periodos(ciclo_id,nombre,numero) VALUES(?,?,?)",cycle,"Trimestre "+p,p); if(p==1) firstPeriod=pid; }
        String[] names={"Ana","Luis","Sofía","Diego","Valeria"};
        for(int grade=1;grade<=3;grade++) {
            long group=Db.insert(c,"INSERT INTO grupos(ciclo_id,grado,nombre) VALUES(?,?,'A')",cycle,grade);
            long assignmentMath=Db.insert(c,"INSERT INTO asignaciones(profesor_id,grupo_id,materia_id) VALUES(?,?,?)",math,group,subjectMath);
            long assignmentSpanish=Db.insert(c,"INSERT INTO asignaciones(profesor_id,grupo_id,materia_id) VALUES(?,?,?)",spanish,group,subjectSpanish);
            for(int n=0;n<names.length;n++) {
                long student=Db.insert(c,"INSERT INTO alumnos(matricula,nombre,apellidos) VALUES(?,?,?)","DEMO-"+grade+"-"+(n+1),names[n],"Ejemplo "+grade);
                long enrollment=Db.insert(c,"INSERT INTO inscripciones(alumno_id,grupo_id,ciclo_id) VALUES(?,?,?)",student,group,cycle);
                for(long assignment:List.of(assignmentMath,assignmentSpanish)) Db.exec(c,"INSERT INTO calificaciones(inscripcion_id,asignacion_id,grupo_id,periodo_id,valor,actualizado_por) VALUES(?,?,?,?,?,?)",enrollment,assignment,group,firstPeriod,6+n,assignment==assignmentMath?math:spanish);
            }
        }
    }
    public static void main(String[] args) throws Exception { initialize();System.out.println("Esquema MySQL inicializado correctamente."); }
    private Bootstrap() {}
}
