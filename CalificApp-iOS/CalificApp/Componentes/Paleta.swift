import SwiftUI

/// Paleta de la app: 5 colores (además del blanco de las tarjetas).
enum Paleta {
    /// Azul marino: barras, títulos y botones principales.
    static let primario = Color(red: 0.118, green: 0.227, blue: 0.373)   // #1E3A5F
    /// Ámbar: detalles y elementos destacados.
    static let acento = Color(red: 0.949, green: 0.647, blue: 0.255)     // #F2A541
    /// Gris azulado muy claro: fondo de las pantallas.
    static let fondo = Color(red: 0.961, green: 0.969, blue: 0.984)      // #F5F7FB
    /// Verde: calificación aprobatoria y mensajes de éxito.
    static let exito = Color(red: 0.180, green: 0.620, blue: 0.420)      // #2E9E6B
    /// Rojo: calificación reprobatoria y errores.
    static let alerta = Color(red: 0.839, green: 0.271, blue: 0.271)     // #D64545

    /// Color según la calificación (6 o más es aprobatoria).
    static func paraCalificacion(_ valor: Double?) -> Color {
        guard let valor else { return .secondary }
        return valor >= 6 ? exito : alerta
    }
}
