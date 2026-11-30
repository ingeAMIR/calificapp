import SwiftUI

/// Coordinación: ciclos escolares. Crear, editar y eliminar (baja lógica).
struct CiclosView: View {
    @Environment(Sesion.self) private var sesion

    @State private var ciclos: [Ciclo] = []
    @State private var editando: Ciclo?
    @State private var mostrarNuevo = false
    @State private var porEliminar: Ciclo?
    @State private var error: String?

    var body: some View {
        List {
            if let error {
                Section { MensajeAviso(texto: error) }
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            Section {
                ForEach(ciclos) { ciclo in
                    Button { editando = ciclo } label: {
                        VStack(alignment: .leading) {
                            Text(ciclo.nombre).font(.body.weight(.medium)).foregroundStyle(.primary)
                            Text("\(ciclo.fechaInicio) → \(ciclo.fechaFin)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions {
                        Button(role: .destructive) { porEliminar = ciclo } label: { Label("Eliminar", systemImage: "trash") }
                    }
                }
            } footer: {
                Text("Toca un ciclo para editarlo. Desliza a la izquierda para eliminarlo.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Paleta.fondo)
        .navigationTitle("Ciclos")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { mostrarNuevo = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $mostrarNuevo) { CicloFormView(ciclo: nil) { await recargar() } }
        .sheet(item: $editando) { c in CicloFormView(ciclo: c) { await recargar() } }
        .confirmationDialog("¿Eliminar \(porEliminar?.nombre ?? "")?",
                            isPresented: Binding(get: { porEliminar != nil }, set: { if !$0 { porEliminar = nil } }),
                            titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) { if let c = porEliminar { Task { await eliminar(c) } } }
        }
        .refreshable { await recargar() }
        .task { await recargar() }
    }

    private func eliminar(_ c: Ciclo) async {
        do { try await sesion.api.eliminar("ciclos/\(c.id)"); error = nil }
        catch { self.error = sesion.mensaje(de: error) }
        await recargar()
    }

    private func recargar() async {
        do {
            let lista: [Ciclo] = try await sesion.api.lista("ciclos", filtros: ["activo": "true"])
            ciclos = lista.sorted { $0.fechaInicio > $1.fechaInicio }
        } catch { self.error = sesion.mensaje(de: error) }
    }
}

/// Alta o edición de un ciclo escolar.
struct CicloFormView: View {
    let ciclo: Ciclo?
    let alGuardar: () async -> Void

    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var dismiss

    @State private var nombre = ""
    @State private var inicio = Date()
    @State private var fin = Date().addingTimeInterval(300 * 86400)
    @State private var guardando = false
    @State private var error: String?

    private static let formato: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private struct Cuerpo: Encodable { let nombre: String; let fechaInicio: String; let fechaFin: String }

    var body: some View {
        NavigationStack {
            Form {
                if let error { MensajeAviso(texto: error).listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
                TextField("Nombre (ej. 2026-2027)", text: $nombre)
                DatePicker("Inicio", selection: $inicio, displayedComponents: .date)
                DatePicker("Fin", selection: $fin, in: inicio..., displayedComponents: .date)
            }
            .navigationTitle(ciclo == nil ? "Nuevo ciclo" : "Editar ciclo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if guardando { ProgressView() } else { Button("Guardar") { Task { await guardar() } } }
                }
            }
            .task {
                if let ciclo {
                    nombre = ciclo.nombre
                    inicio = Self.formato.date(from: ciclo.fechaInicio) ?? inicio
                    fin = Self.formato.date(from: ciclo.fechaFin) ?? fin
                }
            }
        }
    }

    private func guardar() async {
        let n = nombre.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { error = "Escribe el nombre del ciclo."; return }
        guard fin > inicio else { error = "La fecha de fin debe ser posterior al inicio."; return }
        guardando = true
        let cuerpo = Cuerpo(nombre: n, fechaInicio: Self.formato.string(from: inicio), fechaFin: Self.formato.string(from: fin))
        do {
            if let ciclo {
                let _: Ciclo = try await sesion.api.guardar("ciclos/\(ciclo.id)", metodo: "PUT", cuerpo: cuerpo)
            } else {
                let _: Ciclo = try await sesion.api.guardar("ciclos", metodo: "POST", cuerpo: cuerpo)
            }
            await alGuardar()
            dismiss()
        } catch { self.error = sesion.mensaje(de: error) }
        guardando = false
    }
}
