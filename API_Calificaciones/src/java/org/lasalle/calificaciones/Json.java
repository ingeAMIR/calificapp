package org.lasalle.calificaciones;

import com.google.gson.*;
import com.google.gson.stream.JsonReader;
import com.google.gson.stream.JsonToken;
import java.io.StringReader;
import java.math.BigDecimal;
import java.util.*;
import jakarta.ws.rs.core.Response;

public final class Json {
    public static final Gson GSON = new GsonBuilder().serializeNulls().create();
    public static Response response(int status, Object value) {
        return Response.status(status).type("application/json; charset=utf-8").entity(GSON.toJson(value)).build();
    }
    public static JsonObject body(String text, String... allowed) {
        if (text == null || text.length() > 16384) throw new ApiException(400, "Cuerpo JSON ausente o demasiado grande");
        try {
            JsonReader reader = new JsonReader(new StringReader(text));
            reader.setLenient(false);
            // Recorrido estricto antes del parser Gson, que de otro modo acepta JSON permisivo.
            strict(reader,0);
            if (reader.peek() != JsonToken.END_DOCUMENT) throw new IllegalArgumentException();
            JsonElement element = new JsonParser().parse(text);
            if (!element.isJsonObject()) throw new IllegalArgumentException();
            JsonObject obj = element.getAsJsonObject();
            Set<String> keys = Set.of(allowed);
            for (var e : obj.entrySet()) if (!keys.contains(e.getKey())) throw new ApiException(400, "Campo no permitido: " + e.getKey());
            return obj;
        } catch (ApiException e) { throw e; }
        catch (Exception e) { throw new ApiException(400, "JSON inválido"); }
    }
    private static void strict(JsonReader r,int depth) throws java.io.IOException {
        if(depth>16) throw new IllegalArgumentException();
        switch (r.peek()) {
            case BEGIN_OBJECT -> { r.beginObject(); Set<String> seen = new HashSet<>(); while(r.hasNext()) { if (!seen.add(r.nextName())) throw new IllegalArgumentException(); strict(r,depth+1); } r.endObject(); }
            case BEGIN_ARRAY -> { r.beginArray(); while(r.hasNext()) strict(r,depth+1); r.endArray(); }
            case STRING, NUMBER -> r.nextString();
            case BOOLEAN -> r.nextBoolean();
            case NULL -> r.nextNull();
            default -> throw new IllegalArgumentException();
        }
    }
    public static String string(JsonObject b, String key, int max) {
        if (!b.has(key) || !b.get(key).isJsonPrimitive() || !b.getAsJsonPrimitive(key).isString()) throw new ApiException(400, key + " debe ser texto");
        String value = b.get(key).getAsString().trim();
        if (value.isEmpty() || value.length() > max) throw new ApiException(400, key + " es obligatorio (máximo " + max + ")");
        return value;
    }
    public static long number(JsonObject b, String key, long min, long max) {
        try {
            if (!b.has(key) || !b.get(key).isJsonPrimitive() || !b.getAsJsonPrimitive(key).isNumber()) throw new IllegalArgumentException();
            long n = b.get(key).getAsBigDecimal().longValueExact();
            if (n < min || n > max) throw new IllegalArgumentException();
            return n;
        } catch (Exception e) { throw new ApiException(400, key + " debe ser entero entre " + min + " y " + max); }
    }
    public static boolean bool(JsonObject b, String key) {
        if (!b.get(key).isJsonPrimitive() || !b.getAsJsonPrimitive(key).isBoolean()) throw new ApiException(400, key + " debe ser booleano");
        return b.get(key).getAsBoolean();
    }
    public static BigDecimal grade(JsonObject b) {
        try {
            if (!b.get("valor").getAsJsonPrimitive().isNumber()) throw new IllegalArgumentException();
            BigDecimal n = b.get("valor").getAsBigDecimal();
            if (n.compareTo(BigDecimal.ZERO) < 0 || n.compareTo(BigDecimal.TEN) > 0 || n.stripTrailingZeros().scale() > 2) throw new IllegalArgumentException();
            return n;
        } catch (Exception e) { throw new ApiException(400, "valor debe ser de 0 a 10, máximo dos decimales"); }
    }
    private Json() {}
}
