import Foundation

/// Errores que puede mostrar la app.
enum APIError: LocalizedError {
    case sinConexion
    case direccionInvalida
    case servidor(status: Int, mensaje: String)

    var status: Int? {
        if case let .servidor(status, _) = self { return status }
        return nil
    }

    var errorDescription: String? {
        switch self {
        case .sinConexion:
            return "No se pudo conectar con el servidor. Revisa tu conexión o la dirección del servidor."
        case .direccionInvalida:
            return "La dirección del servidor no es válida."
        case let .servidor(status, mensaje):
            switch status {
            case 401: return "Tu sesión expiró. Vuelve a iniciar sesión."
            case 429: return "Demasiados intentos. Espera unos minutos."
            case 500...: return "El servidor no está disponible. Intenta de nuevo."
            default: return mensaje
            }
        }
    }
}

/// Cliente HTTP para la API de calificaciones (URLSession + async/await).
/// El token solo se guarda en memoria (nunca en disco).
@MainActor
final class APIClient {
    var baseURL: URL
    private(set) var token: String?

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }()

    init(baseURL: URL) {
        self.baseURL = baseURL
    }

    // MARK: Autenticación

    func login(email: String, password: String) async throws -> RespuestaLogin {
        struct Cuerpo: Encodable { let email: String; let password: String }
        let datos = try await enviar("auth/login", metodo: "POST", cuerpo: try encoder.encode(Cuerpo(email: email, password: password)))
        let respuesta = try decoder.decode(RespuestaLogin.self, from: datos)
        token = respuesta.token
        return respuesta
    }

    func logout() async {
        if token != nil { _ = try? await enviar("auth/logout", metodo: "POST") }
        token = nil
    }

    func olvidarToken() { token = nil }

    /// Prueba si el servidor responde (GET /salud, no necesita token).
    func probarConexion(_ url: URL) async -> Bool {
        var peticion = URLRequest(url: url.appendingPathComponent("salud"))
        peticion.timeoutInterval = 5
        guard let (_, respuesta) = try? await URLSession.shared.data(for: peticion),
              let http = respuesta as? HTTPURLResponse else { return false }
        return http.statusCode == 200
    }

    // MARK: Lectura

    /// Descarga una lista completa, pidiendo páginas de 100 hasta llegar al total.
    func lista<T: Decodable>(_ ruta: String, filtros: [String: String] = [:]) async throws -> [T] {
        var resultado: [T] = []
        var offset = 0
        while true {
            var query = filtros
            query["limit"] = "100"
            query["offset"] = String(offset)
            let pagina: Pagina<T> = try await obtener(ruta, filtros: query)
            resultado += pagina.datos
            offset += pagina.datos.count
            if pagina.datos.isEmpty || offset >= pagina.total { break }
        }
        return resultado
    }

    func obtener<T: Decodable>(_ ruta: String, filtros: [String: String] = [:]) async throws -> T {
        let datos = try await enviar(ruta, filtros: filtros)
        return try decoder.decode(T.self, from: datos)
    }

    // MARK: Escritura

    /// POST o PUT con un cuerpo JSON. Devuelve el registro que responde la API.
    @discardableResult
    func guardar<C: Encodable, T: Decodable>(_ ruta: String, metodo: String, cuerpo: C) async throws -> T {
        let datos = try await enviar(ruta, metodo: metodo, cuerpo: try encoder.encode(cuerpo))
        return try decoder.decode(T.self, from: datos)
    }

    func eliminar(_ ruta: String, filtros: [String: String] = [:]) async throws {
        _ = try await enviar(ruta, metodo: "DELETE", filtros: filtros)
    }

    // MARK: Petición base

    private func enviar(_ ruta: String, metodo: String = "GET", filtros: [String: String] = [:], cuerpo: Data? = nil) async throws -> Data {
        var url = baseURL
        for parte in ruta.split(separator: "/") { url.appendPathComponent(String(parte)) }
        guard var componentes = URLComponents(url: url, resolvingAgainstBaseURL: false) else { throw APIError.direccionInvalida }
        if !filtros.isEmpty {
            componentes.queryItems = filtros.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let urlFinal = componentes.url else { throw APIError.direccionInvalida }

        var peticion = URLRequest(url: urlFinal)
        peticion.httpMethod = metodo
        peticion.timeoutInterval = 15
        peticion.httpBody = cuerpo
        peticion.setValue("application/json", forHTTPHeaderField: "Accept")
        if cuerpo != nil { peticion.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        if let token { peticion.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }

        let (datos, respuesta) = try await descargar(peticion)

        guard let http = respuesta as? HTTPURLResponse else { throw APIError.sinConexion }
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 { token = nil }
            struct ErrorRemoto: Decodable {
                struct Detalle: Decodable { let mensaje: String }
                let error: Detalle
            }
            let mensaje = (try? decoder.decode(ErrorRemoto.self, from: datos))?.error.mensaje ?? "Error HTTP \(http.statusCode)"
            throw APIError.servidor(status: http.statusCode, mensaje: mensaje)
        }
        return datos
    }

    /// Hace la petición y, si falla la conexión segura (TLS) o el servidor la corta
    /// antes de responder, reintenta una vez. Pasa a veces con el servidor en la nube
    /// justo al abrir la app. Si el handshake TLS falló, la petición nunca llegó,
    /// así que reintentar es seguro también para POST/PUT/DELETE.
    private func descargar(_ peticion: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await URLSession.shared.data(for: peticion)
        } catch let error as URLError {
            let fallaTLS = error.code == .secureConnectionFailed
            let cortadaEnLectura = error.code == .networkConnectionLost && peticion.httpMethod == "GET"
            guard fallaTLS || cortadaEnLectura else { throw APIError.sinConexion }
            try? await Task.sleep(for: .milliseconds(600))
            do {
                return try await URLSession.shared.data(for: peticion)
            } catch {
                throw APIError.sinConexion
            }
        } catch {
            throw APIError.sinConexion
        }
    }
}
