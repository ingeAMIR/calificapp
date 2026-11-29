package org.lasalle.calificaciones;

import com.google.gson.JsonObject;
import java.sql.*;
import java.time.LocalDate;
import java.util.*;

/** Catálogos con nombres SQL cerrados; todos los valores usan PreparedStatement. */
public final class Catalogs {
    static final Map<String,List<String>> FIELDS = Map.of(
        "usuarios",List.of("nombre","email","password","rol","activo"),
        "ciclos",List.of("nombre","fecha_inicio","fecha_fin","activo"),
        "grupos",List.of("ciclo_id","grado","nombre","activo"),
        "materias",List.of("nombre","activo"),
        "alumnos",List.of("matricula","nombre","apellidos","activo"),
        "inscripciones",List.of("alumno_id","grupo_id","ciclo_id","activo"),
        "asignaciones",List.of("profesor_id","grupo_id","materia_id","activo"),
        "periodos",List.of("ciclo_id","nombre","numero","abierto","activo"));
    static final Map<String,Set<String>> IMMUTABLE = Map.of(
        "grupos",Set.of("ciclo_id","grado"), "inscripciones",Set.of("alumno_id","grupo_id","ciclo_id"),
        "asignaciones",Set.of("grupo_id","materia_id"), "periodos",Set.of("ciclo_id","numero"));
    public static void exists(String resource) { if (!FIELDS.containsKey(resource)) throw new ApiException(404,"Recurso no encontrado"); }
    static String columns(String resource) { return resource.equals("usuarios") ? "t.id,t.nombre,t.email,t.rol,t.activo,t.creado_en" : "t.*"; }
    // Visibilidad calculada desde las asignaciones del usuario autenticado, nunca desde un rol enviado por el cliente.
    public static String scope(String r, Auth.User u, List<Object> args) {
        if (u.coordinator()) return "1=1";
        args.add(u.id());
        String assigned = " a JOIN grupos g ON g.id=a.grupo_id JOIN ciclos c ON c.id=g.ciclo_id JOIN materias m ON m.id=a.materia_id WHERE a.profesor_id=? AND a.activo=1 AND g.activo=1 AND c.activo=1 AND m.activo=1";
        return switch(r) {
            case "usuarios" -> "t.id=?";
            case "asignaciones" -> "t.activo=1 AND t.id IN (SELECT a.id FROM asignaciones" + assigned + ")";
            case "grupos" -> "t.activo=1 AND t.id IN (SELECT a.grupo_id FROM asignaciones" + assigned + ")";
            case "materias" -> "t.activo=1 AND t.id IN (SELECT a.materia_id FROM asignaciones" + assigned + ")";
            case "ciclos" -> "t.activo=1 AND t.id IN (SELECT g.ciclo_id FROM asignaciones" + assigned + ")";
            case "periodos" -> "t.activo=1 AND t.ciclo_id IN (SELECT g.ciclo_id FROM asignaciones" + assigned + ")";
            case "inscripciones" -> "t.activo=1 AND t.alumno_id IN (SELECT id FROM alumnos WHERE activo=1) AND t.grupo_id IN (SELECT a.grupo_id FROM asignaciones" + assigned + ")";
            case "alumnos" -> "t.activo=1 AND t.id IN (SELECT i.alumno_id FROM inscripciones i WHERE i.activo=1 AND i.grupo_id IN (SELECT a.grupo_id FROM asignaciones" + assigned + "))";
            default -> throw new ApiException(404,"Recurso no encontrado");
        };
    }
    public static Map<String,Object> get(Connection c, String resource, long id, Auth.User user) throws SQLException {
        exists(resource); List<Object> args = new ArrayList<>(); String scope = scope(resource,user,args); args.add(id);
        return Db.one(c,"SELECT " + columns(resource) + " FROM " + resource + " t WHERE " + scope + " AND t.id=?",args.toArray());
    }
    public static Map<String,Object> list(Connection c, String r, Auth.User u, Map<String,String> filters, int limit, int offset) throws SQLException {
        exists(r);
        if(limit<1 || limit>100 || offset<0) throw new ApiException(400,"limit debe ser 1..100 y offset >= 0");
        List<Object> args = new ArrayList<>(); String where = scope(r,u,args);
        for(var f:filters.entrySet()) {
            String key=f.getKey(); String value=f.getValue();
            if(!FIELDS.get(r).contains(key) || key.equals("password") || !Set.of("activo","ciclo_id","grupo_id","alumno_id","materia_id","profesor_id","rol").contains(key))
                throw new ApiException(400,"Filtro no permitido: " + key);
            if(key.equals("activo")) { if(!Set.of("true","false","1","0").contains(value)) throw new ApiException(400,"activo inválido"); args.add(value.equals("true") || value.equals("1")); }
            else if(key.endsWith("_id")) { try { long id=Long.parseLong(value); if(id<1) throw new NumberFormatException(); args.add(id); } catch(NumberFormatException e) { throw new ApiException(400,key + " inválido"); } }
            else { if(!Set.of("PROFESOR","COORDINADOR").contains(value)) throw new ApiException(400,"rol inválido"); args.add(value); }
            where += " AND t." + key + "=?";
        }
        long total=Db.id(Db.one(c,"SELECT COUNT(*) AS total FROM " + r + " t WHERE " + where,args.toArray()),"total");
        args.add(limit);args.add(offset);
        var rows=Db.rows(c,"SELECT " + columns(r) + " FROM " + r + " t WHERE " + where + " ORDER BY t.id LIMIT ? OFFSET ?",args.toArray());
        return Map.of("datos",rows,"total",total,"limit",limit,"offset",offset);
    }
    public static Map<String,Object> save(Connection c, String r, long id, JsonObject b, Auth.User u) throws SQLException {
        Auth.coordinator(u); exists(r);
        Map<String,Object> before=null;
        // Serializa cambios a coordinadores para impedir desactivar al último por dos peticiones simultáneas.
        if(r.equals("usuarios")) Db.rows(c,"SELECT id FROM usuarios WHERE rol='COORDINADOR' ORDER BY id FOR UPDATE");
        if(id>0) { Db.one(c,"SELECT id FROM " + r + " WHERE id=? FOR UPDATE",id); before=get(c,r,id,u); }
        Map<String,Object> values = new LinkedHashMap<>();
        for(String key:FIELDS.get(r)) {
            if(!b.has(key)) {
                if(id==0 && !Set.of("activo","abierto").contains(key)) throw new ApiException(400,"Falta " + key);
                continue;
            }
            Object v;
            if(key.equals("activo") || key.equals("abierto")) v=Json.bool(b,key);
            else if(key.endsWith("_id")) v=Json.number(b,key,1,Long.MAX_VALUE);
            else if(key.equals("grado") || key.equals("numero")) v=Json.number(b,key,1,3);
            else {
                int max=switch(key) { case "email"->190; case "password"->128; case "matricula"->40; case "apellidos"->150; case "rol"->20; case "fecha_inicio","fecha_fin"->10; case "nombre"->switch(r) { case "grupos"->30; case "ciclos","periodos"->50; case "materias"->100; default->120; }; default->120; };
                v=Json.string(b,key,max);
                if(key.startsWith("fecha_")) try { v=LocalDate.parse(v.toString()).toString(); } catch(Exception e) { throw new ApiException(400,key+" debe tener formato yyyy-MM-dd"); }
                if(key.equals("rol") && !Set.of("COORDINADOR","PROFESOR").contains(v)) throw new ApiException(400,"rol inválido");
                if(key.equals("email")) { v=v.toString().toLowerCase(Locale.ROOT); if(!v.toString().matches("[^\\s@]+@[^\\s@]+\\.[^\\s@]+")) throw new ApiException(400,"email inválido"); }
                if(key.equals("password")) v=Passwords.hash(Passwords.validate(v.toString()));
            }
            if(id>0 && IMMUTABLE.getOrDefault(r,Set.of()).contains(key) && !Objects.toString(before.get(key)).equals(v.toString()))
                throw new ApiException(409,key+" no puede cambiar; crea un registro nuevo para preservar el historial");
            values.put(key.equals("password")?"password_hash":key,v);
        }
        if(values.isEmpty()) throw new ApiException(400,"No hay campos para actualizar");
        Map<String,Object> merged=new HashMap<>(); if(before!=null) merged.putAll(before); merged.putAll(values);
        if(r.equals("ciclos") && !LocalDate.parse(merged.get("fecha_fin").toString()).isAfter(LocalDate.parse(merged.get("fecha_inicio").toString()))) throw new ApiException(400,"fecha_fin debe ser posterior a fecha_inicio");
        boolean validateRelations=id==0 || Boolean.TRUE.equals(values.get("activo"));
        if(r.equals("asignaciones") && (validateRelations || values.containsKey("profesor_id"))) {
            var teacher=Db.one(c,"SELECT rol,activo FROM usuarios WHERE id=? FOR UPDATE",merged.get("profesor_id"));
            if(!teacher.get("rol").equals("PROFESOR") || !Db.yes(teacher,"activo")) throw new ApiException(400,"Se requiere un profesor activo");
            active(c,"grupos",merged.get("grupo_id")); active(c,"materias",merged.get("materia_id"));
        }
        if(r.equals("inscripciones") && validateRelations) { active(c,"alumnos",merged.get("alumno_id")); active(c,"grupos",merged.get("grupo_id")); active(c,"ciclos",merged.get("ciclo_id")); }
        if((r.equals("grupos") || r.equals("periodos")) && validateRelations) active(c,"ciclos",merged.get("ciclo_id"));
        if(r.equals("usuarios") && id>0) {
            boolean disabling=values.containsKey("activo") && !Boolean.TRUE.equals(values.get("activo"));
            boolean demoting=values.containsKey("rol") && !"COORDINADOR".equals(values.get("rol"));
            if("COORDINADOR".equals(before.get("rol")) && Db.yes(before,"activo") && (disabling||demoting)) {
                long count=Db.id(Db.one(c,"SELECT COUNT(*) n FROM usuarios WHERE activo=1 AND rol='COORDINADOR'"),"n");
                if(count<=1) throw new ApiException(409,"Debe existir al menos un coordinador activo");
            }
            if(values.containsKey("rol") && !values.get("rol").equals(before.get("rol")) && Db.id(Db.one(c,"SELECT COUNT(*) n FROM asignaciones WHERE profesor_id=? AND activo=1",id),"n")>0)
                throw new ApiException(409,"Reasigna las clases antes de cambiar el rol del profesor");
        }
        if(id==0) {
            String names=String.join(",",values.keySet()); String marks=String.join(",",Collections.nCopies(values.size(),"?"));
            id=Db.insert(c,"INSERT INTO " + r + "(" + names + ") VALUES(" + marks + ")",values.values().toArray());
        } else {
            List<Object> args=new ArrayList<>(values.values());args.add(id);
            Db.exec(c,"UPDATE " + r + " SET " + String.join(",",values.keySet().stream().map(k->k+"=?").toList()) + " WHERE id=?",args.toArray());
            if(r.equals("usuarios") && (values.containsKey("password_hash")||values.containsKey("rol")||values.containsKey("activo"))) Db.exec(c,"DELETE FROM sesiones WHERE usuario_id=?",id);
        }
        var after=get(c,r,id,u);
        Db.audit(c,u.id(),before==null?"CREAR":"ACTUALIZAR",r,id,before,after);
        return after;
    }
    private static void active(Connection c,String table,Object id) throws SQLException {
        var row=Db.one(c,"SELECT activo FROM "+table+" WHERE id=? FOR UPDATE",id);
        if(!Db.yes(row,"activo")) throw new ApiException(409,"El registro relacionado de "+table+" está inactivo");
    }
    private Catalogs() {}
}
