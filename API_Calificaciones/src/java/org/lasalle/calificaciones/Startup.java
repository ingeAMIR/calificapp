package org.lasalle.calificaciones;
import jakarta.servlet.*;
public class Startup implements ServletContextListener {
    @Override public void contextInitialized(ServletContextEvent event) {
        if(Config.get("DB_AUTO_INIT","false").equals("true")) {
            try { Bootstrap.initialize(); }
            catch(Exception e) { throw new IllegalStateException("No se pudo inicializar MySQL",e); }
        }
    }
}
