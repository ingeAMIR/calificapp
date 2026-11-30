import SwiftUI

/// Coordinación: bitácora de cambios hechos en la API.
struct AuditoriaView: View {
    @Environment(Sesion.self) private var sesion

    @State private var registros: [RegistroAuditoria] = []
    @State private var total = 0
    @State private var usuarios: [Int: String] = [:]
    @State private var cargando = false
    @State private var error: String?

    var body: some View {
        List {
            if let error {
                Section { MensajeAviso(texto: error) }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            Section {
                ForEach(registros) { r in
                    HStack(spacing: 12) {
                        Image(systemName: icono(r.accion)).foregroundStyle(Paleta.primario).frame(width: 28)
                        VStack(alignment: .leading) {
                            Text("\(r.accion) · \(r.recurso) #\(r.registroId)").font(.subheadline.weight(.medium))
                            Text("\(usuarios[r.usuarioId] ?? "Usuario \(r.usuarioId)") · \(r.fecha ?? "")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                if registros.count < total {
                    Button { Task { await cargarMas() } } label: {
                        HStack { Text("Cargar más"); if cargando { Spacer(); ProgressView() } }
                    }
                }
            } footer: { Text("\(total) cambios registrados.") }
        }
        .scrollContentBackground(.hidden)
        .background(Paleta.fondo)
        .navigationTitle("Auditoría")
        .refreshable { registros = []; await cargarMas() }
        .task { await cargarUsuarios(); await cargarMas() }
    }

    private func icono(_ accion: String) -> String {
        switch accion.uppercased() {
        case let a where a.contains("CREA") || a.contains("POST"): "plus.circle"
        case let a where a.contains("ELIM") || a.contains("DELETE"): "trash"
        default: "pencil.circle"
        }
    }

    private func cargarUsuarios() async {
        if let lista: [Usuario] = try? await sesion.api.lista("usuarios") {
            usuarios = Dictionary(lista.map { ($0.id, $0.nombre) }, uniquingKeysWith: { a, _ in a })
        }
    }

    private func cargarMas() async {
        cargando = true
        do {
            let pagina: PaginaAuditoria = try await sesion.api.obtener("reportes/auditoria",
                filtros: ["limit": "50", "offset": String(registros.count)])
            registros += pagina.datos
            total = pagina.total
            error = nil
        } catch { self.error = sesion.mensaje(de: error) }
        cargando = false
    }
}
