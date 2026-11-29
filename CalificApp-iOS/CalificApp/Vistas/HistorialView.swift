import SwiftUI
import SwiftData

/// Historial local (SwiftData) de las capturas hechas desde este iPhone.
struct HistorialView: View {
    @Environment(Sesion.self) private var sesion
    @Environment(\.modelContext) private var contexto
    @Query(sort: \RegistroCaptura.fecha, order: .reverse) private var registros: [RegistroCaptura]

    @State private var confirmarBorrado = false

    /// Solo los registros del usuario conectado.
    private var misRegistros: [RegistroCaptura] {
        registros.filter { $0.propietarioId == sesion.usuario?.id }
    }

    var body: some View {
        Group {
            if misRegistros.isEmpty {
                ContentUnavailableView("Sin capturas todavía", systemImage: "clock",
                                       description: Text("Aquí verás las calificaciones que captures desde este iPhone."))
            } else {
                List {
                    ForEach(misRegistros) { registro in
                        HStack(spacing: 12) {
                            InsigniaCalificacion(valor: registro.accion == "Eliminación" ? nil : registro.valor, tamano: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(registro.alumno).font(.body.weight(.medium))
                                Text("\(registro.materia) · \(registro.grupo) · \(registro.periodo)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(registro.fecha.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            Spacer()
                            Text(registro.accion)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(color(de: registro.accion).opacity(0.15), in: Capsule())
                                .foregroundStyle(color(de: registro.accion))
                        }
                    }
                    .onDelete { indices in
                        let lista = misRegistros
                        for i in indices { contexto.delete(lista[i]) }
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(Paleta.fondo)
        .navigationTitle("Historial")
        .toolbar {
            if !misRegistros.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Borrar todo", role: .destructive) { confirmarBorrado = true }
                }
            }
        }
        .confirmationDialog("¿Borrar el historial de este iPhone?", isPresented: $confirmarBorrado, titleVisibility: .visible) {
            Button("Borrar historial", role: .destructive) {
                for registro in misRegistros { contexto.delete(registro) }
            }
        } message: {
            Text("Solo se borra el registro local. Las calificaciones en el servidor no cambian.")
        }
    }

    private func color(de accion: String) -> Color {
        switch accion {
        case "Captura": return Paleta.exito
        case "Modificación": return Paleta.acento
        default: return Paleta.alerta
        }
    }
}
