package org.lasalle.calificaciones;
import jakarta.ws.rs.WebApplicationException;
import jakarta.ws.rs.core.Response;
import jakarta.ws.rs.ext.*;
import java.sql.SQLException;
import java.util.Map;
import java.util.UUID;
import java.util.logging.*;
@Provider
public class Errors implements ExceptionMapper<Exception> {
    public Response toResponse(Exception e) {
        int status = 500;
        String message = "Error interno; intenta nuevamente";
        if (e instanceof ApiException a) { status = a.status; message = a.getMessage(); }
        else if (e instanceof WebApplicationException w) { status = w.getResponse().getStatus(); message = "Solicitud HTTP inválida"; }
        else if (e instanceof SQLException s) {
            if (s.getSQLState() != null && s.getSQLState().startsWith("23")) { status = 409; message = "Registro duplicado o relación inválida"; }
            else if (s.getErrorCode() == 1213 || s.getErrorCode() == 1205) { status = 409; message = "Cambio simultáneo; recarga e intenta nuevamente"; }
        }
        String request = UUID.randomUUID().toString();
        if (status >= 500) Logger.getLogger("api").log(Level.SEVERE, "Error " + request, e);
        return Json.response(status, Map.of("error", Map.of("status",status,"mensaje",message,"referencia",request)));
    }
}
