package org.lasalle.calificaciones;
import jakarta.ws.rs.*;
import jakarta.ws.rs.container.ContainerRequestContext;
import jakarta.ws.rs.core.*;
import java.sql.*;
import java.util.*;

@Path("reportes") @Produces(MediaType.APPLICATION_JSON)
public class ReportResource {
    @Context ContainerRequestContext request;
    @GET @Path("alumnos/{id}") public Response student(@PathParam("id") long id,@QueryParam("ciclo_id") Long cycle) throws SQLException {
        Auth.coordinator(Auth.user(request));
        if(cycle==null || cycle<1) throw new ApiException(400,"Se requiere ciclo_id");
        try(Connection c=Db.open()) {
            var student=Catalogs.get(c,"alumnos",id,Auth.user(request));
            var enrollment=Db.one(c,"SELECT * FROM inscripciones WHERE alumno_id=? AND ciclo_id=?",id,cycle);
            var grades=Db.rows(c,"""
                SELECT a.id asignacion_id,m.id materia_id,m.nombre materia,p.id periodo_id,p.numero,p.nombre periodo,
                       n.id calificacion_id,n.valor,n.version,n.observaciones,a.activo asignacion_activa,p.activo periodo_activo
                FROM asignaciones a JOIN materias m ON m.id=a.materia_id
                JOIN periodos p ON p.ciclo_id=?
                LEFT JOIN calificaciones n ON n.asignacion_id=a.id AND n.inscripcion_id=? AND n.periodo_id=p.id
                WHERE a.grupo_id=? ORDER BY m.nombre,p.numero
                """,cycle,enrollment.get("id"),enrollment.get("grupo_id"));
            var averages=Db.rows(c,"""
                SELECT m.id materia_id,m.nombre materia,ROUND(AVG(n.valor),2) promedio_capturado,
                       COUNT(n.id) periodos_capturados,COUNT(p.id) periodos_esperados,
                       CASE WHEN COUNT(n.id)=COUNT(p.id) AND COUNT(p.id)>0 THEN ROUND(AVG(n.valor),2) ELSE NULL END promedio_final
                FROM asignaciones a JOIN materias m ON m.id=a.materia_id
                JOIN periodos p ON p.ciclo_id=? AND p.activo=1
                LEFT JOIN calificaciones n ON n.asignacion_id=a.id AND n.inscripcion_id=? AND n.periodo_id=p.id
                WHERE a.grupo_id=? AND a.activo=1 AND m.activo=1 GROUP BY m.id,m.nombre ORDER BY m.nombre
                """,cycle,enrollment.get("id"),enrollment.get("grupo_id"));
            return Json.response(200,Map.of("alumno",student,"inscripcion",enrollment,"calificaciones",grades,"promedios",averages,"criterio","Promedio simple de periodos activos. Sin captura = null; nunca cero. El promedio final requiere todos los periodos activos."));
        }
    }
    @GET @Path("resumen") public Response summary() throws SQLException {
        Auth.coordinator(Auth.user(request));
        try(Connection c=Db.open()) {
            return Json.response(200,Db.one(c,"""
                SELECT (SELECT COUNT(*) FROM alumnos WHERE activo=1) alumnos_activos,
                       (SELECT COUNT(*) FROM usuarios WHERE activo=1 AND rol='PROFESOR') profesores_activos,
                       (SELECT COUNT(*) FROM grupos WHERE activo=1) grupos_activos,
                       (SELECT COUNT(*) FROM calificaciones) calificaciones_capturadas
                """));
        }
    }
    @GET @Path("auditoria") public Response audit(@DefaultValue("100") @QueryParam("limit") int limit,@DefaultValue("0") @QueryParam("offset") int offset) throws SQLException {
        Auth.coordinator(Auth.user(request));
        if(limit<1 || limit>100 || offset<0) throw new ApiException(400,"Paginación inválida");
        try(Connection c=Db.open()) {
            var rows=Db.rows(c,"SELECT * FROM auditoria ORDER BY id DESC LIMIT ? OFFSET ?",limit,offset);
            for(var row:rows) for(String key:List.of("anterior","nuevo")) if(row.get(key)!=null) row.put(key,new com.google.gson.JsonParser().parse(row.get(key).toString()));
            return Json.response(200,Map.of("datos",rows,"total",Db.id(Db.one(c,"SELECT COUNT(*) total FROM auditoria"),"total"),"limit",limit,"offset",offset));
        }
    }
}
