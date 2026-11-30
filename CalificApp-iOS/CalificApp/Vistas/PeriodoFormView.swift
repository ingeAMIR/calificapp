import SwiftUI

/// Coordinación: alta o renombre de un periodo (el ciclo y el número no cambian al editar).
struct PeriodoFormView: View {
    let periodo: Periodo?
    let alGuardar: () async -> Void

    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var dismiss

    @State private var nombre = ""
    @State private var numero = 1
    @State private var cicloId = 0
    @State private var ciclos: [Ciclo] = []
    @State private var guardando = false
    @State private var error: String?

    private struct Nuevo: Encodable { let cicloId: Int; let nombre: String; let numero: Int; let abierto: Bool }
    private struct Cambio: Encodable { let nombre: String }

    var body: some View {
        NavigationStack {
            Form {
                if let error { MensajeAviso(texto: error).listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
                TextField("Nombre (ej. Primer trimestre)", text: $nombre)
                if periodo == nil {
                    Picker("Ciclo", selection: $cicloId) {
                        Text("Elegir").tag(0)
                        ForEach(ciclos) { Text($0.nombre).tag($0.id) }
                    }
                    Picker("Número", selection: $numero) {
                        ForEach(1...3, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle(periodo == nil ? "Nuevo periodo" : "Renombrar periodo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if guardando { ProgressView() } else { Button("Guardar") { Task { await guardar() } } }
                }
            }
            .task {
                if let periodo { nombre = periodo.nombre; return }
                if let lista: [Ciclo] = try? await sesion.api.lista("ciclos", filtros: ["activo": "true"]) {
                    ciclos = lista.sorted { $0.fechaInicio > $1.fechaInicio }
                    cicloId = ciclos.first?.id ?? 0
                }
            }
        }
    }

    private func guardar() async {
        let n = nombre.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { error = "Escribe el nombre del periodo."; return }
        guardando = true
        do {
            if let periodo {
                let _: Periodo = try await sesion.api.guardar("periodos/\(periodo.id)", metodo: "PUT", cuerpo: Cambio(nombre: n))
            } else {
                guard cicloId != 0 else { error = "Elige un ciclo."; guardando = false; return }
                let _: Periodo = try await sesion.api.guardar("periodos", metodo: "POST",
                    cuerpo: Nuevo(cicloId: cicloId, nombre: n, numero: numero, abierto: false))
            }
            try? await sesion.recargarPeriodos()
            await alGuardar()
            dismiss()
        } catch { self.error = sesion.mensaje(de: error) }
        guardando = false
    }
}
