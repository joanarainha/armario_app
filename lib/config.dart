// Serve para saber se a app está a correr no browser
import 'package:flutter/foundation.dart';

/// Endereço do servidor da API.
/// - Chrome (web) e Windows: o servidor corre no mesmo computador -> localhost.
/// - Emulador Android: o computador vê-se como 10.0.2.2.
/// - Telemóvel Android a sério: usa --dart-define=API_HOST=http://IP_DO_PC:3000
// Endereço opcional dado ao correr a app
const String _apiHostOverride = String.fromEnvironment('API_HOST');

// Escolhe o endereço do servidor conforme onde a app corre
String get apiHost {
  // Se foi dado um endereço, usa esse
  if (_apiHostOverride.isNotEmpty) return _apiHostOverride;
  // No browser usa localhost
  if (kIsWeb) return 'http://localhost:3000';
  // No emulador Android o computador chama-se 10.0.2.2
  if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:3000';
  // Nos outros casos usa localhost
  return 'http://localhost:3000';
}

// Endereço base da API
String get apiBase => '$apiHost/api';
