package org.lasalle.calificaciones;

import java.io.*;
import java.nio.file.*;
import java.util.Properties;

/** Variables de entorno en Railway; archivo privado fuera del WAR en local. */
public final class Config {
    private static final Properties LOCAL = load();
    private static Properties load() {
        Properties p = new Properties();
        String file = System.getProperty("app.config", System.getenv("APP_CONFIG"));
        if (file != null) try (Reader r = Files.newBufferedReader(Path.of(file))) { p.load(r); }
        catch (IOException e) { throw new IllegalStateException("No se pudo leer APP_CONFIG", e); }
        return p;
    }
    public static String get(String key, String fallback) {
        String value = System.getenv(key);
        return value == null ? LOCAL.getProperty(key, fallback) : value;
    }
    public static String required(String key) {
        String value = get(key, "");
        if (value.isBlank()) throw new IllegalStateException("Falta configurar " + key);
        return value;
    }
    private Config() {}
}
