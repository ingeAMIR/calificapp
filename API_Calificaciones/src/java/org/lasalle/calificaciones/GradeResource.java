package org.lasalle.calificaciones;
import jakarta.ws.rs.*;
import jakarta.ws.rs.container.ContainerRequestContext;
import jakarta.ws.rs.core.*;
import java.sql.*;
import java.util.*;

@Path("calificaciones") @Produces(MediaType.APPLICATION_JSON)
public class GradeResource {
    @Context ContainerRequestContext request;
    @GET public Response list(@Context UriInfo uri,@DefaultValue("100") @QueryParam("limit") int limit,@DefaultValue("0") @QueryParam("offset") int offset) throws SQLException {
        Map<String,String> filters=new LinkedHashMap<>();
        uri.getQueryParameters().forEach((k,v)-> { if(!Set.of("limit","offset").contains(k)) filters.put(k,v.getFirst()); });
        try(Connection c=Db.open()) { return Json.response(200,Grades.list(c,Auth.user(request),filters,limit,offset)); }
    }
    @GET @Path("{id}") public Response get(@PathParam("id") long id) throws SQLException {
        try(Connection c=Db.open()) { return Json.response(200,Grades.get(c,id,Auth.user(request))); }
    }
    @POST @Consumes(MediaType.APPLICATION_JSON) public Response create(String text) throws SQLException { return save(0,text); }
    @PUT @Path("{id}") @Consumes(MediaType.APPLICATION_JSON) public Response update(@PathParam("id") long id,String text) throws SQLException {
        if(id<1) throw new ApiException(400,"id inválido"); return save(id,text);
    }
    private Response save(long id,String text) throws SQLException {
        var b=id==0?Json.body(text,"inscripcion_id","asignacion_id","periodo_id","valor","observaciones"):Json.body(text,"valor","observaciones","version");
        try(Connection c=Db.open()) {
            c.setAutoCommit(false);
            try { var result=Grades.save(c,id,b,Auth.user(request));c.commit();return Json.response(id==0?201:200,result); }
            catch(Exception e) { c.rollback();throw e; }
        }
    }
    @DELETE @Path("{id}") public Response delete(@PathParam("id") long id,@QueryParam("version") Long version) throws SQLException {
        Auth.coordinator(Auth.user(request));
        if(version==null || version<1) throw new ApiException(400,"Se requiere ?version=N para eliminar");
        try(Connection c=Db.open()) {
            c.setAutoCommit(false);
            try { Grades.delete(c,id,version,Auth.user(request));c.commit();return Response.noContent().build(); }
            catch(Exception e) { c.rollback();throw e; }
        }
    }
}
