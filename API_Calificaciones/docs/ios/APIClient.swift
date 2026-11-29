import Foundation

// Ejemplo para integrar en Xcode. No contiene claves ni URL de nube inventada.
struct UsuarioDTO: Codable, Sendable, Identifiable {
    let id: Int
    let nombre: String
    let email: String
    let rol: String
}

struct LoginDTO: Decodable, Sendable {
    let token: String
    let tipo: String
    let expiraEn: String
    let usuario: UsuarioDTO
}

struct Pagina<T: Decodable & Sendable>: Decodable, Sendable {
    let datos: [T]
    let total: Int
    let limit: Int
    let offset: Int
}

struct AsignacionDTO: Decodable, Sendable, Identifiable {
    let id: Int
    let profesorId: Int
    let grupoId: Int
    let materiaId: Int
    let activo: Bool
}

struct AlumnoDTO: Decodable, Sendable, Identifiable {
    let id: Int
    let matricula: String
    let nombre: String
    let apellidos: String
    let activo: Bool
}

struct InscripcionDTO: Decodable, Sendable, Identifiable {
    let id: Int
    let alumnoId: Int
    let grupoId: Int
    let cicloId: Int
    let activo: Bool
}

struct CalificacionDTO: Decodable, Sendable, Identifiable {
    let id: Int
    let inscripcionId: Int
    let asignacionId: Int
    let periodoId: Int
    let alumnoId: Int
    let alumnoNombre: String
    let apellidos: String
    let materiaNombre: String
    let periodoNombre: String
    let valor: Double
    let observaciones: String
    let version: Int
    let actualizadoEn: String
}

struct ErrorRemoto: Decodable {
    struct Detalle: Decodable { let status: Int; let mensaje: String; let referencia: String }
    let error: Detalle
}

enum APIError: Error, LocalizedError {
    case direccionInvalida
    case respuestaInvalida
    case servidor(Int, String)
    var errorDescription: String? {
        switch self {
        case .direccionInvalida: return "La dirección de la API no es válida."
        case .respuestaInvalida: return "La API no devolvió una respuesta HTTP válida."
        case let .servidor(_, mensaje): return mensaje
        }
    }
}

actor APIClient {
    private let baseURL: URL
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder
    private var token: String?

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
        decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
    }

    // El token se mantiene en memoria. Si se necesita recordar sesión, usar Keychain.
    func login(email: String, password: String) async throws -> LoginDTO {
        struct Body: Encodable { let email: String; let password: String }
        let data = try await send("auth/login", method: "POST", body: encoder.encode(Body(email: email, password: password)))
        let result = try decoder.decode(LoginDTO.self, from: data)
        token = result.token
        return result
    }

    func logout() async throws {
        defer { token = nil }
        _ = try await send("auth/logout", method: "POST")
    }

    func me() async throws -> UsuarioDTO {
        try await get("auth/me")
    }

    func get<T: Decodable & Sendable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        let data = try await send(path, query: query)
        return try decoder.decode(T.self, from: data)
    }

    func asignaciones() async throws -> Pagina<AsignacionDTO> {
        try await get("asignaciones")
    }

    func inscripciones(grupoId: Int, offset: Int = 0) async throws -> Pagina<InscripcionDTO> {
        try await get("inscripciones", query: [
            URLQueryItem(name: "grupo_id", value: String(grupoId)),
            URLQueryItem(name: "activo", value: "true"),
            URLQueryItem(name: "offset", value: String(offset))
        ])
    }

    func calificaciones(asignacionId: Int, periodoId: Int, offset: Int = 0) async throws -> Pagina<CalificacionDTO> {
        try await get("calificaciones", query: [
            URLQueryItem(name: "asignacion_id", value: String(asignacionId)),
            URLQueryItem(name: "periodo_id", value: String(periodoId)),
            URLQueryItem(name: "offset", value: String(offset))
        ])
    }

    func crearCalificacion(inscripcionId: Int, asignacionId: Int, periodoId: Int, valor: Double, observaciones: String = "") async throws -> CalificacionDTO {
        struct Body: Encodable { let inscripcionId: Int; let asignacionId: Int; let periodoId: Int; let valor: Double; let observaciones: String }
        let body = Body(inscripcionId: inscripcionId, asignacionId: asignacionId, periodoId: periodoId, valor: valor, observaciones: observaciones)
        let data = try await send("calificaciones", method: "POST", body: encoder.encode(body))
        return try decoder.decode(CalificacionDTO.self, from: data)
    }

    func actualizarCalificacion(id: Int, valor: Double, observaciones: String, version: Int) async throws -> CalificacionDTO {
        struct Body: Encodable { let valor: Double; let observaciones: String; let version: Int }
        let data = try await send("calificaciones/\(id)", method: "PUT", body: encoder.encode(Body(valor: valor, observaciones: observaciones, version: version)))
        return try decoder.decode(CalificacionDTO.self, from: data)
    }

    func eliminarCalificacion(id: Int, version: Int) async throws {
        _ = try await send("calificaciones/\(id)", method: "DELETE", query: [URLQueryItem(name: "version", value: String(version))])
    }

    private func send(_ path: String, method: String = "GET", query: [URLQueryItem] = [], body: Data? = nil) async throws -> Data {
        var url = baseURL
        for component in path.split(separator: "/") { url.appendPathComponent(String(component)) }
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { throw APIError.direccionInvalida }
        if !query.isEmpty { components.queryItems = query }
        guard let requestURL = components.url else { throw APIError.direccionInvalida }
        var request = URLRequest(url: requestURL)
        request.httpMethod = method
        request.timeoutInterval = 20
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.respuestaInvalida }
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 { token = nil }
            let message = (try? decoder.decode(ErrorRemoto.self, from: data))?.error.mensaje ?? "Error HTTP \(http.statusCode)"
            throw APIError.servidor(http.statusCode, message)
        }
        return data
    }
}
