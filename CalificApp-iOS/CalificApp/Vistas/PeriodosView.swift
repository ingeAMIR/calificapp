import SwiftUI

/// Coordinación: abrir o cerrar periodos de captura.
struct PeriodosView: View {
    @Environment(Sesion.self) private var sesion

    @State private var actualizando: Int?
    @State private var error: String?
    @State private var mostrarNuevo = false
    @State private var porEditar: Periodo?
    @State private var porEliminar: Periodo?

    var body: some View {
        List {
            if let error {
                Section { MensajeAviso(texto: error) }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                ForEach(sesion.periodos) { periodo in
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill((periodo.abierto ? Paleta.exito : Paleta.alerta).opacity(0.15))
                                .frame(width: 40, height: 40)
                            Image(systemName: periodo.abierto ? "lock.open.fill" : "lock.fill")
                                .foregroundStyle(periodo.abierto ? Paleta.exito : Paleta.alerta)
                        }
                        VStack(alignment: .leading) {
                            Text(periodo.nombre).font(.body.weight(.medium))
                            Text(periodo.abierto ? "Abierto para captura" : "Cerrado")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if actualizando == periodo.id {
                            ProgressView()
                        } else {
                            Button(periodo.abierto ? "Cerrar" : "Abrir") {
                                Task { await cambiar(periodo, abierto: !periodo.abierto) }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(periodo.abierto ? Paleta.alerta : Paleta.exito)
                            .controlSize(.small)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) { porEliminar = periodo } label: { Label("Eliminar", systemImage: "trash") }
                        Button { porEditar = periodo } label: { Label("Renombrar", systemImage: "pencil") }
                            .tint(Paleta.primario)
                    }
                }
            } footer: {
                Text("Cuando un periodo está cerrado, los profesores ya no pueden capturar ni modificar calificaciones en él. Desliza un periodo para renombrarlo o eliminarlo.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Paleta.fondo)
        .navigationTitle("Periodos")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { mostrarNuevo = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $mostrarNuevo) { PeriodoFormView(periodo: nil) { await recargar() } }
        .sheet(item: $porEditar) { p in PeriodoFormView(periodo: p) { await recargar() } }
        .confirmationDialog("¿Eliminar \(porEliminar?.nombre ?? "")?",
                            isPresented: Binding(get: { porEliminar != nil }, set: { if !$0 { porEliminar = nil } }),
                            titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) { if let p = porEliminar { Task { await eliminar(p) } } }
        } message: {
            Text("Las calificaciones capturadas en él se conservan.")
        }
        .refreshable { await recargar() }
        .task { await recargar() }
    }

    private struct CambioPeriodo: Encodable {
        let abierto: Bool
    }

    private func cambiar(_ periodo: Periodo, abierto: Bool) async {
        actualizando = periodo.id
        do {
            let _: Periodo = try await sesion.api.guardar("periodos/\(periodo.id)", metodo: "PUT", cuerpo: CambioPeriodo(abierto: abierto))
            try await sesion.recargarPeriodos()
            error = nil
        } catch {
            self.error = sesion.mensaje(de: error)
        }
        actualizando = nil
    }

    private func eliminar(_ periodo: Periodo) async {
        do { try await sesion.api.eliminar("periodos/\(periodo.id)"); error = nil }
        catch { self.error = sesion.mensaje(de: error) }
        await recargar()
    }

    private func recargar() async {
        do {
            try await sesion.recargarPeriodos()
            error = nil
        } catch {
            self.error = sesion.mensaje(de: error)
        }
    }
}
