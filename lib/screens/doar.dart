import 'package:flutter/material.dart';

import '../api.dart';
import '../zona.dart';
import '../widgets.dart';

/// Coloca a peça para doação com a posição do GPS (o servidor arredonda-a a ~500 m).
Future<bool> doarPeca(BuildContext context, Map<String, dynamic> peca) async {
  // Pede confirmação ao utilizador
  final sim = await confirmar(
    context,
    titulo: 'Doar "${peca['titulo']}"?',
    texto: 'Vamos usar a tua localização aproximada (cerca de 500 m) para outras pessoas encontrarem a peça perto delas. Nunca mostramos a tua morada.',
    botao: 'Doar',
  );
  // Se disse que não, sai
  if (!sim || !context.mounted) return false;
  // Obtém a localização (GPS ou zona escolhida)
  final loc = await obterLocalizacao(context);
  // Se cancelou, sai
  if (loc == null || !context.mounted) return false;
  // Envia a doação à API com as coordenadas
  final ok = await tentar(context, () => Api.doar(peca['id'] as int, loc.$1, loc.$2));
  if (ok && context.mounted) mostrarMensagem(context, 'Peça colocada para doação.');
  return ok;
}

// Ecrã "Doar": lista as peças que se podem doar
class DoarScreen extends StatefulWidget {
  const DoarScreen({super.key});
  @override
  State<DoarScreen> createState() => _DoarScreenState();
}

// Estado do ecrã
class _DoarScreenState extends State<DoarScreen> {
  // Sobe para recarregar a lista
  int _versao = 0;

  @override
  // Desenha o ecrã
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Doar')),
      // Carrega as peças da API
      body: CarregarLista<List<Map<String, dynamic>>>(
        key: ValueKey(_versao),
        // Só as peças no armário ou já disponíveis
        carregar: () async => (await Api.pecas()).where((p) => p['estado'] == 'no_armario' || p['estado'] == 'disponivel').toList(),
        construir: (context, pecas, recarregar) {
          // Se não há peças, mostra uma mensagem
          if (pecas.isEmpty) {
            return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Não tens peças para doar. Adiciona primeiro uma peça ao armário.', textAlign: TextAlign.center)));
          }
          // Lista com "puxar para atualizar"
          return RefreshIndicator(
            onRefresh: recarregar,
            child: ListView(padding: const EdgeInsets.all(12), children: [
              const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 12), child: Text('Escolhe a peça que queres doar.')),
              // Um cartão por cada peça
              for (final p in pecas)
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    // Miniatura da foto
                    leading: SizedBox(width: 56, height: 56, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: FotoPeca(p['foto'] as String?))),
                    title: Text(p['titulo'] as String),
                    subtitle: Text('Tamanho ${p['tamanho']}'),
                    // Se já está disponível mostra a etiqueta, senão o botão Doar
                    trailing: p['estado'] == 'disponivel'
                        ? const EstadoChip('Já disponível')
                        : FilledButton(
                            // Ao tocar, doa a peça e recarrega a lista
                            onPressed: () async {
                              final ok = await doarPeca(context, p);
                              if (ok) setState(() => _versao++);
                            },
                            child: const Text('Doar'),
                          ),
                  ),
                ),
            ]),
          );
        },
      ),
    );
  }
}
