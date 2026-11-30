import SwiftUI

/// Pantalla de inicio de sesión.
struct LoginView: View {
    @Environment(Sesion.self) private var sesion

    @AppStorage("recordarCorreo") private var recordarCorreo = true
    @AppStorage("correoGuardado") private var correoGuardado = ""

    @State private var email = ""
    @State private var password = ""
    @State private var cargando = false
    @State private var error: String?
    @State private var mostrarServidor = false

    var body: some View {
        ZStack(alignment: .top) {
            Paleta.fondo.ignoresSafeArea()

            // Fondo decorativo superior
            Paleta.primario
                .frame(height: 300)
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 40, bottomTrailingRadius: 40))
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    encabezado
                    formulario
                    Text("Usa la cuenta que te dio la coordinación.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 20)
                .padding(.top, 30)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .overlay(alignment: .topTrailing) {
            Button {
                mostrarServidor = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding()
            }
            .accessibilityLabel("Servidor")
        }
        .sheet(isPresented: $mostrarServidor) {
            ServidorView()
        }
        .onAppear {
            if recordarCorreo && email.isEmpty { email = correoGuardado }
        }
    }

    private var encabezado: some View {
        VStack(spacing: 10) {
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
            Text("CalificApp")
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
            Text("Captura y consulta de calificaciones")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    private var formulario: some View {
        VStack(spacing: 14) {
            Text("Iniciar sesión")
                .font(.title3.bold())
                .foregroundStyle(Paleta.primario)
                .frame(maxWidth: .infinity, alignment: .leading)

            CampoTexto(titulo: "Correo", icono: "envelope", texto: $email, teclado: .emailAddress)
                .textContentType(.username)
            CampoTexto(titulo: "Contraseña", icono: "lock", texto: $password, esSeguro: true)
                .textContentType(.password)

            Toggle("Recordar mi correo", isOn: $recordarCorreo)
                .tint(Paleta.acento)
                .font(.subheadline)

            if let error {
                MensajeAviso(texto: error)
            }

            BotonPrincipal(titulo: "Entrar", icono: "arrow.right.circle.fill", cargando: cargando) {
                Task { await entrar() }
            }
        }
        .padding(20)
        .background(.white, in: RoundedRectangle(cornerRadius: 24))
        .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
    }

    private func entrar() async {
        let correo = email.trimmingCharacters(in: .whitespaces)
        guard !correo.isEmpty, !password.isEmpty else {
            error = "Escribe tu correo y contraseña."
            return
        }
        cargando = true
        error = nil
        do {
            try await sesion.iniciarSesion(email: correo, password: password)
            correoGuardado = recordarCorreo ? correo : ""
            password = ""
        } catch let e as APIError where e.status == 401 {
            error = "Correo o contraseña incorrectos."
        } catch {
            self.error = error.localizedDescription
        }
        cargando = false
    }
}

/// Hoja para configurar la dirección del servidor y probar la conexión.
struct ServidorView: View {
    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var dismiss

    @AppStorage(Sesion.claveURL) private var url = Sesion.urlPorDefecto

    enum Tipo: String, CaseIterable, Identifiable {
        case nube = "Nube"
        case local = "Local (Mac)"
        case personalizado = "Otra"
        var id: String { rawValue }

        /// Dirección fija de cada opción (la personalizada la escribe el usuario).
        var direccion: String? {
            switch self {
            case .nube: Sesion.urlPorDefecto
            case .local: Sesion.urlLocal
            case .personalizado: nil
            }
        }
    }

    @State private var tipo: Tipo = .nube
    @State private var probando = false
    @State private var resultado: Bool?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Conexión", selection: $tipo) {
                        ForEach(Tipo.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    TextField("http://servidor/API_Calificaciones/api", text: $url)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .disabled(tipo != .personalizado)
                        .foregroundStyle(tipo == .personalizado ? .primary : .secondary)
                } header: {
                    Text("Dirección de la API")
                } footer: {
                    Text("Nube: servidor publicado del equipo (requiere Internet). Local: el backend corriendo en esta Mac con Docker, solo para el simulador.")
                }

                Section {
                    Button {
                        Task { await probar() }
                    } label: {
                        HStack {
                            Label("Probar conexión", systemImage: "antenna.radiowaves.left.and.right")
                            Spacer()
                            if probando {
                                ProgressView()
                            } else if let resultado {
                                Image(systemName: resultado ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundStyle(resultado ? Paleta.exito : Paleta.alerta)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Servidor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
            .onAppear {
                tipo = Tipo.allCases.first { $0.direccion == url } ?? .personalizado
            }
            .onChange(of: tipo) { _, nuevo in
                if let direccion = nuevo.direccion { url = direccion }
                resultado = nil
            }
            .onChange(of: url) { _, _ in resultado = nil }
        }
        .presentationDetents([.medium, .large])
    }

    private func probar() async {
        guard let direccion = URL(string: url.trimmingCharacters(in: .whitespaces)) else {
            resultado = false
            return
        }
        probando = true
        resultado = await sesion.api.probarConexion(direccion)
        probando = false
    }
}

#Preview {
    LoginView()
        .environment(Sesion())
}
