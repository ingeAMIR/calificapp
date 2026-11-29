package org.lasalle.calificaciones;

import jakarta.annotation.Priority;
import jakarta.ws.rs.Priorities;
import jakarta.ws.rs.container.*;
import jakarta.ws.rs.core.Response;
import jakarta.ws.rs.ext.Provider;
import java.sql.*;
import java.util.*;

@Provider @PreMatching @Priority(Priorities.AUTHENTICATION)
public class Auth implements ContainerRequestFilter, ContainerResponseFilter {
    public record User(long id, String nombre, String email, String rol) {
        public boolean coordinator() { return "COORDINADOR".equals(rol); }
        public Map<String,Object> json() { return Map.of("id",id,"nombre",nombre,"email",email,"rol",rol); }
    }
    public static User user(ContainerRequestContext context) { return (User)context.getProperty("user"); }
    public static void coordinator(User user) { if (!user.coordinator()) throw new ApiException(403,"Solo el coordinador puede realizar esta acción"); }
    @Override public void filter(ContainerRequestContext req) {
        try {
            if(req.hasEntity()) {
                byte[] bytes=req.getEntityStream().readNBytes(16385);
                if(bytes.length>16384) throw new ApiException(413,"El cuerpo excede 16 KiB");
                req.setEntityStream(new java.io.ByteArrayInputStream(bytes));
            }
            if (req.getMethod().equals("OPTIONS")) { req.abortWith(Response.noContent().build()); return; }
            String path = req.getUriInfo().getPath();
            if ((path.equals("salud") && req.getMethod().equals("GET")) || (path.equals("auth/login") && req.getMethod().equals("POST"))) return;
            String header = req.getHeaderString("Authorization");
            if (header == null || !header.matches("Bearer [A-Za-z0-9_-]{43}")) throw new ApiException(401,"Se requiere una sesión válida");
            String hash = Passwords.digest(header.substring(7));
            try (Connection c = Db.open()) {
                var rows = Db.rows(c,"SELECT u.id,u.nombre,u.email,u.rol FROM sesiones s JOIN usuarios u ON u.id=s.usuario_id WHERE s.token_hash=? AND s.expira_en>UTC_TIMESTAMP() AND u.activo=1",hash);
                if (rows.isEmpty()) throw new ApiException(401,"Sesión vencida o inválida");
                var r = rows.getFirst();
                req.setProperty("user",new User(Db.id(r,"id"),(String)r.get("nombre"),(String)r.get("email"),(String)r.get("rol")));
                req.setProperty("tokenHash",hash);
            }
        } catch (Exception e) { req.abortWith(new Errors().toResponse(e)); }
    }
    @Override public void filter(ContainerRequestContext req, ContainerResponseContext res) {
        res.getHeaders().putSingle("Cache-Control","no-store");
        res.getHeaders().putSingle("X-Content-Type-Options","nosniff");
        String origin = req.getHeaderString("Origin");
        String allowed = Config.get("CORS_ORIGINS","");
        if (origin != null && Arrays.asList(allowed.split(",")).contains(origin)) {
            res.getHeaders().putSingle("Access-Control-Allow-Origin",origin);
            res.getHeaders().putSingle("Vary","Origin");
            res.getHeaders().putSingle("Access-Control-Allow-Methods","GET,POST,PUT,DELETE,OPTIONS");
            res.getHeaders().putSingle("Access-Control-Allow-Headers","Authorization,Content-Type");
        }
    }
}
