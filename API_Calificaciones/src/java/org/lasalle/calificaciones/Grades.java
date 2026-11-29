package org.lasalle.calificaciones;

import com.google.gson.JsonObject;
import java.sql.*;
import java.util.*;

public final class Grades {
    static final String FROM = " FROM calificaciones n JOIN inscripciones i ON i.id=n.inscripcion_id JOIN alumnos e ON e.id=i.alumno_id JOIN asignaciones a ON a.id=n.asignacion_id JOIN materias m ON m.id=a.materia_id JOIN grupos g ON g.id=n.grupo_id JOIN ciclos c ON c.id=g.ciclo_id JOIN periodos p ON p.id=n.periodo_id";
    static final String SELECT = "SELECT n.*,e.id alumno_id,e.matricula,e.nombre alumno_nombre,e.apellidos,m.id materia_id,m.nombre materia_nombre,g.grado,g.nombre grupo_nombre,g.ciclo_id,p.nombre periodo_nombre,a.profesor_id";
    static String scope(Auth.User u,List<Object> args) {
        if(u.coordinator()) return "1=1";
        args.add(u.id());
        return "a.profesor_id=? AND a.activo=1 AND i.activo=1 AND e.activo=1 AND m.activo=1 AND g.activo=1 AND c.activo=1 AND p.activo=1";
    }
    public static Map<String,Object> get(Connection c,long id,Auth.User u) throws SQLException {
        List<Object> args=new ArrayList<>();String where=scope(u,args);args.add(id);
        return Db.one(c,SELECT+FROM+" WHERE "+where+" AND n.id=?",args.toArray());
    }
    public static Map<String,Object> list(Connection c,Auth.User u,Map<String,String> filters,int limit,int offset) throws SQLException {
        if(limit<1 || limit>100 || offset<0) throw new ApiException(400,"limit debe ser 1..100 y offset >= 0");
        Map<String,String> columns=Map.of("alumno_id","e.id","grupo_id","g.id","ciclo_id","g.ciclo_id","materia_id","m.id","asignacion_id","a.id","periodo_id","p.id","inscripcion_id","i.id");
        List<Object> args=new ArrayList<>();String where=scope(u,args);
        for(var f:filters.entrySet()) {
            if(!columns.containsKey(f.getKey())) throw new ApiException(400,"Filtro no permitido: "+f.getKey());
            try { long v=Long.parseLong(f.getValue()); if(v<1) throw new NumberFormatException(); args.add(v); }
            catch(NumberFormatException e) { throw new ApiException(400,"Filtro inválido: "+f.getKey()); }
            where+=" AND "+columns.get(f.getKey())+"=?";
        }
        long total=Db.id(Db.one(c,"SELECT COUNT(*) total"+FROM+" WHERE "+where,args.toArray()),"total");
        args.add(limit);args.add(offset);
        return Map.of("datos",Db.rows(c,SELECT+FROM+" WHERE "+where+" ORDER BY n.id LIMIT ? OFFSET ?",args.toArray()),"total",total,"limit",limit,"offset",offset);
    }
    public static Map<String,Object> save(Connection c,long id,JsonObject b,Auth.User u) throws SQLException {
        Map<String,Object> before=null;
        long enrollment,assignment,period;
        if(id>0) {
            // Bloqueo y comparación de versión para no perder cambios entre dos dispositivos.
            Db.one(c,"SELECT id FROM calificaciones WHERE id=? FOR UPDATE",id);
            before=get(c,id,u);
            long version=Json.number(b,"version",1,Integer.MAX_VALUE);
            if(version!=Db.id(before,"version")) throw new ApiException(409,"La calificación cambió; recarga antes de guardar");
            enrollment=Db.id(before,"inscripcion_id"); assignment=Db.id(before,"asignacion_id"); period=Db.id(before,"periodo_id");
        } else {
            enrollment=Json.number(b,"inscripcion_id",1,Long.MAX_VALUE);
            assignment=Json.number(b,"asignacion_id",1,Long.MAX_VALUE);
            period=Json.number(b,"periodo_id",1,Long.MAX_VALUE);
        }
        var a=Db.one(c,"SELECT * FROM asignaciones WHERE id=? FOR UPDATE",assignment);
        if(!u.coordinator() && Db.id(a,"profesor_id")!=u.id()) throw new ApiException(403,"La materia y grupo no están asignados a tu usuario");
        var i=Db.one(c,"SELECT * FROM inscripciones WHERE id=? FOR UPDATE",enrollment);
        var p=Db.one(c,"SELECT * FROM periodos WHERE id=? FOR UPDATE",period);
        if(Db.id(a,"grupo_id")!=Db.id(i,"grupo_id")) throw new ApiException(400,"El alumno no pertenece al grupo de esa asignación");
        if(Db.id(i,"ciclo_id")!=Db.id(p,"ciclo_id")) throw new ApiException(400,"El periodo pertenece a otro ciclo escolar");
        var g=Db.one(c,"SELECT activo FROM grupos WHERE id=? FOR UPDATE",a.get("grupo_id"));
        var cycle=Db.one(c,"SELECT activo FROM ciclos WHERE id=? FOR UPDATE",i.get("ciclo_id"));
        var student=Db.one(c,"SELECT activo FROM alumnos WHERE id=? FOR UPDATE",i.get("alumno_id"));
        var subject=Db.one(c,"SELECT activo FROM materias WHERE id=? FOR UPDATE",a.get("materia_id"));
        if(!Db.yes(a,"activo") || !Db.yes(i,"activo") || !Db.yes(p,"activo") || !Db.yes(g,"activo") || !Db.yes(cycle,"activo") || !Db.yes(student,"activo") || !Db.yes(subject,"activo"))
            throw new ApiException(409,"No se pueden capturar calificaciones en registros dados de baja");
        if(!u.coordinator() && !Db.yes(p,"abierto")) throw new ApiException(403,"El periodo está cerrado; solo el coordinador puede corregirlo");
        var value=Json.grade(b);
        String notes=id>0?(String)before.get("observaciones"):"";
        if(b.has("observaciones")) {
            if(!b.get("observaciones").isJsonPrimitive() || !b.getAsJsonPrimitive("observaciones").isString()) throw new ApiException(400,"observaciones debe ser texto");
            notes=b.get("observaciones").getAsString().trim();
            if(notes.length()>500) throw new ApiException(400,"observaciones admite hasta 500 caracteres");
        }
        if(id==0) id=Db.insert(c,"INSERT INTO calificaciones(inscripcion_id,asignacion_id,grupo_id,periodo_id,valor,observaciones,actualizado_por) VALUES(?,?,?,?,?,?,?)",enrollment,assignment,a.get("grupo_id"),period,value,notes,u.id());
        else Db.exec(c,"UPDATE calificaciones SET valor=?,observaciones=?,version=version+1,actualizado_por=? WHERE id=?",value,notes,u.id(),id);
        var after=get(c,id,u);
        Db.audit(c,u.id(),before==null?"CREAR":"ACTUALIZAR","calificaciones",id,before,after);
        return after;
    }
    public static void delete(Connection c,long id,long version,Auth.User u) throws SQLException {
        Auth.coordinator(u);
        Db.one(c,"SELECT id FROM calificaciones WHERE id=? FOR UPDATE",id);
        var before=get(c,id,u);
        if(Db.id(before,"version")!=version) throw new ApiException(409,"La calificación cambió; recarga antes de eliminar");
        Db.exec(c,"DELETE FROM calificaciones WHERE id=?",id);
        Db.audit(c,u.id(),"ELIMINAR","calificaciones",id,before,null);
    }
    private Grades() {}
}
