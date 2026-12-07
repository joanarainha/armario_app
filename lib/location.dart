// Plugin que lê o GPS
import 'package:geolocator/geolocator.dart';

import 'api.dart';

/// Lê a posição do GPS (sensor 2 do projeto), a pedir permissão se for preciso.
Future<Position> posicaoAtual() async {
  // Confirma que a localização está ligada
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw ApiException('A localização está desligada. Ativa-a no dispositivo.');
  }
  // Vê se a app já tem permissão
  var p = await Geolocator.checkPermission();
  // Se não tem, pede ao utilizador
  if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
  // Se recusou, avisa
  if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
    throw ApiException('Sem permissão para usar a localização.');
  }
  // Lê a posição atual (precisão média, espera no máximo 15 segundos)
  return Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 15)),
  );
}
