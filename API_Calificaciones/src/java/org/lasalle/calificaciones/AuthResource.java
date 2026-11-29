package org.lasalle.calificaciones;

import jakarta.ws.rs.*;
import jakarta.ws.rs.container.ContainerRequestContext;
import jakarta.ws.rs.core.*;
import java.sql.*;
import java.time.Instant;
import java.util.*;

@Path("auth") @Produces(MediaType.APPLICATION_JSON)
public class AuthResource {
    @Context ContainerRequestContext request;
    // Ventanas limitadas y acotadas; una réplica para la presentación.
    private record Attempts(int count, long until) {}
    private static final Map<String,Attempts> ATTEMPTS = new HashMap<>();
    private static final String DUMMY = Passwords.hash(Passwords.randomToken());
    private static synchronized void attempt(String email) {
        long now = System.currentTimeMillis();
        ATTEMPTS.entrySet().removeIf(e -> e.getValue().until < now);
        Attempts a = ATTEMPTS.getOrDefault(email,new Attempts(0,now+300000));
        if (a.count>=10 || (!ATTEMPTS.containsKey(email) && ATTEMPTS.size()>=10000)) throw new ApiException(429,"Demasiados intentos; espera cinco minutos");
        ATTEMPTS.put(email,new Attempts(a.count+1,a.until));
    }
    private static synchronized void reset(String email) { ATTEMPTS.remove(email); }
    @POST @Path("login") @Consumes(MediaType.APPLICATION_JSON)
    public Response login(String text) throws SQLException {
        var b = Json.body(text,"email","password");
        String email = Json.string(b,"email",190).toLowerCase(Locale.ROOT);
        String password = Json.string(b,"password",128);
        attempt(email);
        try (Connection c = Db.open()) {
            c.setAutoCommit(false);
            try {
                var rows = Db.rows(c,"SELECT * FROM usuarios WHERE email=? FOR UPDATE",email);
                var u = rows.isEmpty() ? null : rows.getFirst();
                boolean valid = Passwords.verify(password,u == null ? DUMMY : (String)u.get("password_hash"));
                if (!valid || u == null || !Db.yes(u,"activo")) throw new ApiException(401,"Correo o contraseña incorrectos");
                String token = Passwords.randomToken();
                Instant expires = Instant.now().plusSeconds(28800);
                Db.exec(c,"DELETE FROM sesiones WHERE expira_en<=UTC_TIMESTAMP()");
                Db.exec(c,"INSERT INTO sesiones(token_hash,usuario_id,expira_en) VALUES(?,?,?)",Passwords.digest(token),u.get("id"),Timestamp.from(expires));
                c.commit(); reset(email);
                return Json.response(200,Map.of("token",token,"tipo","Bearer","expira_en",expires.toString(),"usuario",new Auth.User(Db.id(u,"id"),(String)u.get("nombre"),email,(String)u.get("rol")).json()));
            } catch (Exception e) { c.rollback(); throw e; }
        }
    }
    @GET @Path("me") public Response me() { return Json.response(200,Auth.user(request).json()); }
    @POST @Path("logout") public Response logout() throws SQLException {
        try (Connection c = Db.open()) { Db.exec(c,"DELETE FROM sesiones WHERE token_hash=?",request.getProperty("tokenHash")); }
        return Response.noContent().build();
    }
    @PUT @Path("password") @Consumes(MediaType.APPLICATION_JSON)
    public Response password(String text) throws SQLException {
        var b = Json.body(text,"actual","nueva");
        String actual = Json.string(b,"actual",128);
        String nueva = Passwords.validate(Json.string(b,"nueva",128));
        try (Connection c = Db.open()) {
            c.setAutoCommit(false);
            try {
                var u = Db.one(c,"SELECT password_hash FROM usuarios WHERE id=? FOR UPDATE",Auth.user(request).id());
                if (!Passwords.verify(actual,(String)u.get("password_hash"))) throw new ApiException(401,"Contraseña actual incorrecta");
                Db.exec(c,"UPDATE usuarios SET password_hash=? WHERE id=?",Passwords.hash(nueva),Auth.user(request).id());
                Db.exec(c,"DELETE FROM sesiones WHERE usuario_id=?",Auth.user(request).id());
                c.commit();
            } catch (Exception e) { c.rollback(); throw e; }
        }
        return Json.response(200,Map.of("mensaje","Contraseña actualizada. Inicia sesión nuevamente."));
    }
}
