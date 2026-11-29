package org.lasalle.calificaciones;
import jakarta.ws.rs.*;
import jakarta.ws.rs.core.Response;
import java.util.Map;
@Path("salud")
public class HealthResource {
    @GET public Response health() {
        try(var c=Db.open()) {
            Db.one(c,"SELECT COUNT(*) n FROM usuarios");
            return Json.response(200,Map.of("estado","ok","base_de_datos","MySQL","version","1.0.0"));
        } catch(Exception e) { return Json.response(503,Map.of("estado","no_disponible")); }
    }
}
