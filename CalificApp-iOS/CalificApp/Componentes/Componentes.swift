import SwiftUI

// MARK: - Componentes reutilizables de la app

/// Tarjeta de un curso (materia + grupo). Usa ZStack para el ícono sobre el fondo de color.
struct TarjetaCurso: View {
    let curso: Curso

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Paleta.primario)
                    .frame(width: 56, height: 56)
                Image(systemName: icono)
                    .font(.title2)
                    .foregroundStyle(Paleta.acento)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(curso.materia.nombre)
                    .font(.headline)
                    .foregroundStyle(Paleta.primario)
                Text("Grupo \(curso.grupo.titulo)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let profesor = curso.profesor {
                    Label(profesor, systemImage: "person")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
    }

    /// Ícono según el nombre de la materia.
    private var icono: String {
        let nombre = curso.materia.nombre.lowercased()
        if nombre.contains("mate") { return "function" }
        if nombre.contains("espa") { return "text.book.closed" }
        if nombre.contains("cien") { return "atom" }
        if nombre.contains("hist") { return "building.columns" }
        if nombre.contains("ingl") { return "globe" }
        return "book"
    }
}

/// Campo de texto con ícono. Puede ocultar el texto (contraseñas).
struct CampoTexto: View {
    let titulo: String
    let icono: String
    @Binding var texto: String
    var esSeguro = false
    var teclado: UIKeyboardType = .default

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icono)
                .foregroundStyle(Paleta.primario)
                .frame(width: 22)
            Group {
                if esSeguro {
                    SecureField(titulo, text: $texto)
                } else {
                    TextField(titulo, text: $texto)
                        .keyboardType(teclado)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Paleta.primario.opacity(0.15)))
    }
}

/// Botón principal de la app. Muestra un indicador mientras carga.
struct BotonPrincipal: View {
    let titulo: String
    var icono: String? = nil
    var color: Color = Paleta.primario
    var cargando = false
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            HStack(spacing: 8) {
                if cargando {
                    ProgressView().tint(.white)
                } else if let icono {
                    Image(systemName: icono)
                }
                Text(titulo).fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(.white)
            .background(color, in: RoundedRectangle(cornerRadius: 14))
        }
        .disabled(cargando)
        .opacity(cargando ? 0.8 : 1)
    }
}

/// Círculo con la calificación, en verde (aprobada) o rojo (reprobada).
struct InsigniaCalificacion: View {
    let valor: Double?
    var tamano: CGFloat = 44

    var body: some View {
        ZStack {
            Circle()
                .fill(Paleta.paraCalificacion(valor).opacity(0.15))
            Text(valor?.textoCalificacion ?? "–")
                .font(.system(size: tamano * 0.36, weight: .bold, design: .rounded))
                .foregroundStyle(Paleta.paraCalificacion(valor))
        }
        .frame(width: tamano, height: tamano)
    }
}

/// Tarjeta pequeña con un número y su descripción (estadísticas).
struct TarjetaDato: View {
    let titulo: String
    let valor: String
    let icono: String
    var color: Color = Paleta.primario

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icono)
                .foregroundStyle(color)
            Text(valor)
                .font(.title2.bold())
                .foregroundStyle(Paleta.primario)
            Text(titulo)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.white, in: RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
    }
}

/// Círculo con las iniciales de una persona.
struct AvatarIniciales: View {
    let iniciales: String
    var tamano: CGFloat = 40
    var color: Color = Paleta.primario

    var body: some View {
        ZStack {
            Circle().fill(color)
            Text(iniciales)
                .font(.system(size: tamano * 0.38, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: tamano, height: tamano)
    }
}

/// Aviso de error o información.
struct MensajeAviso: View {
    let texto: String
    var color: Color = Paleta.alerta
    var icono = "exclamationmark.triangle.fill"

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icono)
            Text(texto)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(color)
        .padding(12)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}

#Preview("Componentes") {
    ScrollView {
        VStack(spacing: 16) {
            TarjetaCurso(curso: Curso(
                asignacion: Asignacion(id: 1, profesorId: 2, grupoId: 1, materiaId: 1, activo: true),
                grupo: Grupo(id: 1, cicloId: 1, grado: 1, nombre: "A", activo: true),
                materia: Materia(id: 1, nombre: "Matemáticas", activo: true),
                profesor: "Profesor de Matemáticas"))
            CampoTexto(titulo: "Correo", icono: "envelope", texto: .constant(""))
            BotonPrincipal(titulo: "Entrar", icono: "arrow.right") {}
            HStack {
                InsigniaCalificacion(valor: 9.5)
                InsigniaCalificacion(valor: 5)
                InsigniaCalificacion(valor: nil)
                AvatarIniciales(iniciales: "AG")
            }
            HStack {
                TarjetaDato(titulo: "Alumnos", valor: "15", icono: "person.3")
                TarjetaDato(titulo: "Promedio", valor: "8.2", icono: "chart.bar", color: Paleta.exito)
            }
            MensajeAviso(texto: "No se pudo conectar con el servidor.")
        }
        .padding()
    }
    .background(Paleta.fondo)
}
