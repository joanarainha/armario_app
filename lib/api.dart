// Para converter JSON em dados e ao contrário
import 'dart:convert';

// http faz os pedidos à API
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
// Escolher fotos da câmara ou da galeria
import 'package:image_picker/image_picker.dart';
// Guarda dados simples no telemóvel (o token)
import 'package:shared_preferences/shared_preferences.dart';

// Endereço da API
import 'config.dart';

// Erro com a mensagem que vem da API
class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);
  @override
  String toString() => message;
}

/// Cliente da API do Armário Consciente. Guarda o token da sessão no telemóvel.
// Classe com todas as chamadas à API
class Api {
  // Token da sessão atual
  static String? token;
  // Dados do utilizador com sessão
  static Map<String, dynamic>? user;

  // Verdadeiro se há sessão iniciada
  static bool get loggedIn => token != null;
  // Verdadeiro se o utilizador é administrador
  static bool get isAdmin => user?['tipo'] == 'administrador';

  // Lê a sessão guardada no telemóvel
  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    token = p.getString('token');
    final u = p.getString('user');
    user = u == null ? null : jsonDecode(u) as Map<String, dynamic>;
  }

  // Guarda o token e o utilizador no telemóvel e em memória
  static Future<void> _saveSession(Map<String, dynamic> body) async {
    token = body['token'] as String;
    user = Map<String, dynamic>.from(body['utilizador'] as Map);
    final p = await SharedPreferences.getInstance();
    await p.setString('token', token!);
    await p.setString('user', jsonEncode(user));
  }

  // Termina a sessão: apaga token e utilizador
  static Future<void> logout() async {
    token = null;
    user = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('token');
    await p.remove('user');
  }

  // Cabeçalhos de todos os pedidos (JSON e token)
  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  // Monta o endereço completo do pedido
  static Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$apiBase$path').replace(queryParameters: query);

  // Trata a resposta: devolve os dados ou lança erro
  static dynamic _handle(http.Response r) {
    dynamic body;
    // Se há corpo, converte de JSON
    if (r.body.isNotEmpty) {
      try {
        body = jsonDecode(utf8.decode(r.bodyBytes));
      } catch (_) {}
    }
    // Se o estado for erro (>=400), lança erro com a mensagem da API
    if (r.statusCode >= 400) {
      final msg = body is Map && body['erro'] != null ? body['erro'].toString() : 'Erro ${r.statusCode}.';
      throw ApiException(msg, r.statusCode);
    }
    return body;
  }

  // Corre um pedido com limite de 15 segundos e trata falhas de ligação
  static Future<dynamic> _run(Future<http.Response> Function() call) async {
    try {
      final r = await call().timeout(const Duration(seconds: 15));
      return _handle(r);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Não consegui ligar ao servidor. Confirma que a API está a correr e que estás na mesma rede.');
    }
  }

  // Pedido GET
  static Future<dynamic> _get(String path, [Map<String, String>? q]) =>
      _run(() => http.get(_uri(path, q), headers: _headers));
  // Pedido POST
  static Future<dynamic> _post(String path, [Object? body]) =>
      _run(() => http.post(_uri(path), headers: _headers, body: body == null ? null : jsonEncode(body)));

  // ---- Sessão ----
  // Inicia sessão e guarda a sessão
  static Future<void> login(String email, String palavraPasse) async {
    final b = await _post('/auth/login', {'email': email.trim(), 'palavra_passe': palavraPasse});
    await _saveSession(b as Map<String, dynamic>);
  }

  // Cria conta e inicia sessão
  static Future<void> registo(String nome, String email, String palavraPasse) async {
    final b = await _post('/auth/registo', {'nome': nome.trim(), 'email': email.trim(), 'palavra_passe': palavraPasse});
    await _saveSession(b as Map<String, dynamic>);
  }

  // Edita o nome e o email do utilizador (ecrã "Editar perfil")
  static Future<void> editarPerfil(String nome, String email) async {
    final b = await _run(() => http.put(_uri('/auth/eu'), headers: _headers, body: jsonEncode({'nome': nome.trim(), 'email': email.trim()})));
    await _saveSession(b as Map<String, dynamic>);
  }

  // Altera a palavra-passe (ecrã "Alterar palavra-passe")
  static Future<void> alterarPalavraPasse(String atual, String nova) =>
      _run(() => http.put(_uri('/auth/palavra-passe'), headers: _headers, body: jsonEncode({'atual': atual, 'nova': nova})));

  // ---- Armário ----
  // Lista as categorias
  static Future<List<Map<String, dynamic>>> categorias() async =>
      _list(await _get('/categorias'));

  // Lista as peças do armário (com filtros)
  static Future<List<Map<String, dynamic>>> pecas({int? categoriaId, bool esquecidas = false}) async =>
      _list(await _get('/pecas', {
        if (categoriaId != null) 'categoria_id': '$categoriaId',
        if (esquecidas) 'esquecidas': 'true',
      }));

  // Cria uma peça, com foto opcional
  static Future<Map<String, dynamic>> criarPeca(Map<String, String> campos, XFile? foto) =>
      _enviarPeca('POST', '/pecas', campos, foto);

  // Altera uma peça
  static Future<Map<String, dynamic>> atualizarPeca(int id, Map<String, String> campos, XFile? foto) =>
      _enviarPeca('PUT', '/pecas/$id', campos, foto);

  // Envia a peça como formulário com foto (multipart)
  static Future<Map<String, dynamic>> _enviarPeca(String metodo, String caminho, Map<String, String> campos, XFile? foto) async {
    final req = http.MultipartRequest(metodo, _uri(caminho));
    // Junta o token
    req.headers['Authorization'] = 'Bearer $token';
    // Junta os campos de texto
    req.fields.addAll(campos);
    // Se há foto, lê os bytes e descobre o tipo
    if (foto != null) {
      final bytes = await foto.readAsBytes();
      final mime = (foto.mimeType != null && foto.mimeType!.startsWith('image/')) ? foto.mimeType! : _mimeFromName(foto.name);
      final ext = mime.split('/').last;
      req.files.add(http.MultipartFile.fromBytes('foto', bytes, filename: 'foto.$ext', contentType: MediaType.parse(mime)));
    }
    // Envia e trata a resposta
    final body = await _run(() async => http.Response.fromStream(await req.send()));
    return Map<String, dynamic>.from(body as Map);
  }

  // Descobre o tipo da imagem pelo nome do ficheiro
  static String _mimeFromName(String n) {
    final l = n.toLowerCase();
    if (l.endsWith('.png')) return 'image/png';
    if (l.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  // Apaga uma peça
  static Future<void> apagarPeca(int id) => _run(() => http.delete(_uri('/pecas/$id'), headers: _headers));
  // Marca como usada
  static Future<void> marcarUso(int id) => _post('/pecas/$id/uso');
  // Doa uma peça com a localização
  static Future<void> doar(int id, double lat, double lng) =>
      _post('/pecas/$id/doacao', {'latitude': lat, 'longitude': lng});

  // ---- Descobrir ----
  // Lista doações, com pesquisa e filtro por distância
  static Future<List<Map<String, dynamic>>> doacoes({String? q, double? lat, double? lng, double raioKm = 10}) async =>
      _list(await _get('/doacoes', {
        if (q != null && q.isNotEmpty) 'q': q,
        if (lat != null && lng != null) ...{'lat': '$lat', 'lng': '$lng', 'raio_km': '$raioKm'},
      }));

  // Pede uma doação
  static Future<void> pedir(int pecaId) => _post('/doacoes/$pecaId/pedidos');

  // ---- Pedidos ----
  // Lista pedidos feitos ou recebidos
  static Future<List<Map<String, dynamic>>> pedidos(String tipo) async =>
      _list(await _get('/pedidos', {'tipo': tipo}));

  // Aceita ou recusa um pedido
  static Future<void> responder(int id, String estado) =>
      _run(() => http.patch(_uri('/pedidos/$id'), headers: _headers, body: jsonEncode({'estado': estado})));
  // Cancela um pedido
  static Future<void> cancelarPedido(int id) => _run(() => http.delete(_uri('/pedidos/$id'), headers: _headers));
  // Doador confirma a entrega
  static Future<void> confirmarEntrega(int id) => _post('/pedidos/$id/entrega');
  // Recetor confirma a receção
  static Future<void> confirmarRececao(int id) => _post('/pedidos/$id/rececao');


  // ---- Administração (RF12 a RF15) ----
  // Estatísticas do admin
  static Future<Map<String, dynamic>> estatisticas() async =>
      Map<String, dynamic>.from(await _get('/estatisticas') as Map);

  // Lista todos os utilizadores (admin)
  static Future<List<Map<String, dynamic>>> utilizadores() async => _list(await _get('/utilizadores'));

  // Bloqueia um utilizador com motivo
  static Future<void> bloquearUtilizador(int id, String motivo) => _post('/utilizadores/$id/bloqueio', {'motivo': motivo});
  // Desbloqueia um utilizador
  static Future<void> desbloquearUtilizador(int id) =>
      _run(() => http.delete(_uri('/utilizadores/$id/bloqueio'), headers: _headers));
  // Remove um utilizador
  static Future<void> removerUtilizador(int id) =>
      _run(() => http.delete(_uri('/utilizadores/$id'), headers: _headers));

  // Cria categoria
  static Future<void> criarCategoria(String nome) => _post('/categorias', {'nome': nome});
  // Muda o nome de uma categoria
  static Future<void> editarCategoria(int id, String nome) =>
      _run(() => http.put(_uri('/categorias/$id'), headers: _headers, body: jsonEncode({'nome': nome})));
  // Apaga uma categoria
  static Future<void> apagarCategoria(int id) =>
      _run(() => http.delete(_uri('/categorias/$id'), headers: _headers));

  // Converte a resposta numa lista de mapas
  static List<Map<String, dynamic>> _list(dynamic b) =>
      (b as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  /// URL completo de uma foto guardada no servidor (a API devolve /uploads/...).
  static String? fotoUrl(String? foto) => foto == null ? null : '$apiHost$foto';
}
