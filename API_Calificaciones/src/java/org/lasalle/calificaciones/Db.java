package org.lasalle.calificaciones;

import java.sql.*;
import java.util.*;

public final class Db {
    public static Connection open() throws SQLException {
        String host = Config.get("MYSQLHOST", "127.0.0.1");
        String port = Config.get("MYSQLPORT", "3306");
        String db = Config.get("MYSQLDATABASE", "calificaciones");
        if (!host.matches("[a-zA-Z0-9.\\-]+") || !port.matches("[0-9]{1,5}") || !db.matches("[a-zA-Z0-9_]+"))
            throw new IllegalStateException("Configuración MySQL inválida");
        try { Class.forName("com.mysql.cj.jdbc.Driver"); }
        catch (ClassNotFoundException e) { throw new IllegalStateException(e); }
        Properties p = new Properties();
        p.setProperty("user", Config.required("MYSQLUSER"));
        p.setProperty("password", Config.required("MYSQLPASSWORD"));
        p.setProperty("sslMode", Config.get("MYSQL_SSL_MODE", "PREFERRED"));
        p.setProperty("allowPublicKeyRetrieval", Config.get("MYSQL_ALLOW_PUBLIC_KEY_RETRIEVAL", "false"));
        p.setProperty("characterEncoding", "UTF-8");
        p.setProperty("connectionTimeZone", "UTC");
        p.setProperty("forceConnectionTimeZoneToSession", "true");
        p.setProperty("connectTimeout", "5000");
        p.setProperty("socketTimeout", "15000");
        return DriverManager.getConnection("jdbc:mysql://" + host + ":" + port + "/" + db, p);
    }
    public static PreparedStatement statement(Connection c, String sql, Object... args) throws SQLException {
        PreparedStatement p = c.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);
        for (int i = 0; i < args.length; i++) p.setObject(i + 1, args[i]);
        return p;
    }
    public static List<Map<String,Object>> rows(Connection c, String sql, Object... args) throws SQLException {
        try (PreparedStatement p = statement(c, sql, args); ResultSet rs = p.executeQuery()) {
            List<Map<String,Object>> rows = new ArrayList<>();
            ResultSetMetaData m = rs.getMetaData();
            while (rs.next()) {
                Map<String,Object> row = new LinkedHashMap<>();
                for (int i = 1; i <= m.getColumnCount(); i++) {
                    Object v = rs.getObject(i);
                    if (v instanceof Timestamp t) v = t.toInstant().toString();
                    else if (v instanceof java.sql.Date d) v = d.toString();
                    row.put(m.getColumnLabel(i), v);
                }
                rows.add(row);
            }
            return rows;
        }
    }
    public static Map<String,Object> one(Connection c, String sql, Object... args) throws SQLException {
        var rows = rows(c, sql, args);
        if (rows.isEmpty()) throw new ApiException(404, "Registro no encontrado");
        return rows.getFirst();
    }
    public static int exec(Connection c, String sql, Object... args) throws SQLException {
        try (var p = statement(c, sql, args)) { return p.executeUpdate(); }
    }
    public static long insert(Connection c, String sql, Object... args) throws SQLException {
        try (var p = statement(c, sql, args)) {
            p.executeUpdate();
            try (var r = p.getGeneratedKeys()) { r.next(); return r.getLong(1); }
        }
    }
    public static void audit(Connection c, long actor, String action, String resource, long id, Object before, Object after) throws SQLException {
        exec(c, "INSERT INTO auditoria(usuario_id,accion,recurso,registro_id,anterior,nuevo) VALUES(?,?,?,?,?,?)",
            actor, action, resource, id, before == null ? null : Json.GSON.toJson(before), after == null ? null : Json.GSON.toJson(after));
    }
    public static long id(Map<String,Object> row, String key) { return ((Number)row.get(key)).longValue(); }
    public static boolean yes(Map<String,Object> row, String key) {
        Object v = row.get(key); return Boolean.TRUE.equals(v) || (v instanceof Number n && n.intValue() != 0);
    }
    private Db() {}
}
