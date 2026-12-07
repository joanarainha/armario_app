import 'package:flutter/material.dart';

import 'api.dart';
import 'location.dart';
import 'widgets.dart';

/// Zonas para escolher à mão quando o GPS ou a permissão não estão disponíveis (RNF03).
/// Cada zona é (latitude, longitude) do centro da cidade.
const zonas = <String, (double, double)>{
  'Porto': (41.15, -8.61),
  'Lisboa': (38.72, -9.14),
  'Braga': (41.55, -8.42),
  'Coimbra': (40.21, -8.43),
  'Aveiro': (40.64, -8.65),
  'Faro': (37.02, -7.93),
};

// Mostra uma lista de zonas para escolher
Future<(double, double)?> escolherZona(BuildContext context) {
  // Abre uma caixa de diálogo
  return showDialog<(double, double)>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('Escolhe a tua zona'),
      children: [
        // Um botão por cada zona
        for (final e in zonas.entries)
          // Ao tocar, fecha a caixa e devolve as coordenadas
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, e.value), child: Text(e.key)),
      ],
    ),
  );
}

/// Tenta o GPS; se falhar (sem permissão ou localização desligada), pede a zona à mão.
/// Devolve (latitude, longitude) ou null se a pessoa cancelar.
// Primeiro tenta o GPS
Future<(double, double)?> obterLocalizacao(BuildContext context) async {
  try {
    // Lê a posição
    final p = await posicaoAtual();
    return (p.latitude, p.longitude);
  // Se o GPS falhou com uma mensagem nossa, mostra-a
  } on ApiException catch (e) {
    // Se o ecrã já fechou, não faz nada
    if (!context.mounted) return null;
    // Avisa o utilizador
    mostrarMensagem(context, '${e.message} Escolhe a zona à mão.');
    // Deixa escolher a zona à mão
    return escolherZona(context);
  // Qualquer outro erro: mesma solução
  } catch (_) {
    if (!context.mounted) return null;
    mostrarMensagem(context, 'Não foi possível ler o GPS. Escolhe a zona à mão.');
    return escolherZona(context);
  }
}
