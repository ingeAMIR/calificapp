# Requisitos y reparto del proyecto final

Fuente revisada: `ProyectoFinalSwiftUI2026.pdf`, ubicado en la carpeta superior. La fecha indicada es el **30 de noviembre de 2026**.

El giro propuesto es una aplicación administrativa para secundaria: centraliza las calificaciones que distintos profesores capturan por materia y grupo, de manera que la coordinación pueda consultar y corregir información sin consolidar archivos separados. El profesor tiene permisos limitados a sus asignaciones; la coordinación gestiona los catálogos y la vista global.

| Requisito del PDF | Aporte del backend / trabajo del equipo |
| --- | --- |
| API REST para almacenamiento remoto | Backend Java + MySQL implementado y probado localmente; publicación pendiente de acceso al hosting |
| SwiftData para almacenamiento local | Equipo iOS: caché por usuario y limpieza al cerrar sesión; guía incluida |
| NavigationView/NavigationStack y tres vistas principales | Equipo iOS: login → grupos/materias → alumnos → detalle/captura |
| Detalle desde lista y flujo modal | Equipo iOS: detalle de alumno y modal para capturar calificación/agregar alumno según rol |
| Tres componentes reutilizables | Equipo iOS: tarjeta de materia, campo de entrada, botón principal |
| Text, Image y cuatro tipos de controles | Equipo iOS: TextField, Button, Picker y Toggle; incluir Text e Image |
| VStack, HStack, ZStack; List o ScrollView | Equipo iOS |
| Paleta de máximo cinco colores | Equipo de diseño |
| @State | Equipo iOS para formularios y estado local |
| Documento de propuesta, Figma y logotipo | Equipo de documentación/diseño |
| Proyecto Xcode funcional | Equipo iOS integra el contrato HTTP y valida en simulador/dispositivo |

El PDF no impone Java, Tomcat, tres trimestres ni escala 0–10. Java/Jersey/Tomcat siguen el trabajo de clase aportado; MySQL y los permisos de profesor/coordinador siguen la solicitud del equipo. Tres trimestres y escala 0–10 son decisiones iniciales documentadas.

Para la exposición: entrar como profesor de Matemáticas, mostrar sus tres grupos, editar una nota, intentar una operación prohibida; entrar como coordinador, mostrar la boleta con ambas materias, registrar un alumno a mitad de ciclo y darlo de baja conservando historial. Mostrar MySQL Workbench y una consulta REST desde Postman para explicar la persistencia.
