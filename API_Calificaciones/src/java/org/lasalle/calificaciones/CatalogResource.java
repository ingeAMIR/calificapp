package org.lasalle.calificaciones;

import jakarta.ws.rs.*;
import jakarta.ws.rs.container.ContainerRequestContext;
import jakarta.ws.rs.core.*;
import java.sql.*;
import java.util.*;

@Path("{recurso:usuarios|ciclos|grupos|materias|alumnos|inscripciones|asignaciones|periodos}")
@Produces(MediaType.APPLICATION_JSON)
public class CatalogResource {
    @Context ContainerRequestContext request;
    @PathParam("recurso") String resource;
    @GET public Response list(@Context UriInfo uri,@DefaultValue("100") @QueryParam("limit") int limit,@DefaultValue("0") @QueryParam("offset") int offset) throws SQLException {
        Map<String,String> filters=new LinkedHashMap<>();
        uri.getQueryParameters().forEach((k,v)-> { if(!Set.of("limit","offset").contains(k)) filters.put(k,v.getFirst()); });
        try(Connection c=Db.open()) { return Json.response(200,Catalogs.list(c,resource,Auth.user(request),filters,limit,offset)); }
    }
    @GET @Path("{id}") public Response get(@PathParam("id") long id) throws SQLException {
        try(Connection c=Db.open()) { return Json.response(200,Catalogs.get(c,resource,id,Auth.user(request))); }
    }
    @POST @Consumes(MediaType.APPLICATION_JSON) public Response create(String text) throws SQLException { return save(0,text,201); }
    @PUT @Path("{id}") @Consumes(MediaType.APPLICATION_JSON) public Response update(@PathParam("id") long id,String text) throws SQLException {
        if(id<1) throw new ApiException(400,"id inválido"); return save(id,text,200);
    }
    private Response save(long id,String text,int status) throws SQLException {
        Auth.coordinator(Auth.user(request));
        var body=Json.body(text,Catalogs.FIELDS.get(resource).toArray(String[]::new));
        try(Connection c=Db.open()) {
            c.setAutoCommit(false);
            try { var result=Catalogs.save(c,resource,id,body,Auth.user(request)); c.commit(); return Json.response(status,result); }
            catch(Exception e) { c.rollback(); throw e; }
        }
    }
    @DELETE @Path("{id}") public Response delete(@PathParam("id") long id) throws SQLException {
        save(id,"{\"activo\":false}",200); return Response.noContent().build();
    }
}
