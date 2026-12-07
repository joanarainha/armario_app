import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';
import 'add_peca.dart';
import 'doar.dart';

// Ecrã de detalhe de uma peça
class PecaDetalheScreen extends StatelessWidget {
  // Dados da peça recebidos do ecrã anterior
  final Map<String, dynamic> peca;
  const PecaDetalheScreen({super.key, required this.peca});

  @override
  // Desenha o ecrã
  Widget build(BuildContext context) {
    // Id da peça
    final id = peca['id'] as int;
    // Verdadeiro se a peça ainda está no armário
    final noArmario = peca['estado'] == 'no_armario';
    // Data do último uso (pode não existir)
    final ultimoUso = peca['ultimo_uso'] as String?;
    return Scaffold(
      // Título da peça na barra de topo
      appBar: AppBar(title: Text(peca['titulo'] as String)),
      body: ListView(children: [
        // Foto grande (a mesma tag Hero faz a animação)
        FotoPeca(peca['foto'] as String?, height: 280, heroTag: 'peca-${peca['id']}'),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Estado da peça
            EstadoChip(estadosPeca[peca['estado']] ?? '${peca['estado']}'),
            const SizedBox(height: 12),
            // Informações da peça
            Text('Tamanho: ${peca['tamanho']}'),
            Text('Conservação: ${peca['estado_conservacao']}'),
            Text(ultimoUso == null ? 'Ainda não marcaste esta peça como usada.' : 'Última vez usada: $ultimoUso'),
            // Só mostra a descrição se existir
            if ((peca['descricao'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 12),
              Text(peca['descricao'] as String),
            ],
            const SizedBox(height: 24),
            // Os botões "Usei hoje" e "Doar" só aparecem se a peça está no armário
            if (noArmario) ...[
              FilledButton.icon(
                onPressed: () async {
                  // Marca a peça como usada
                  final ok = await tentar(context, () => Api.marcarUso(id));
                  // Se correu bem, avisa e volta atrás
                  if (ok && context.mounted) {
                    mostrarMensagem(context, 'Marcada como usada hoje.');
                    Navigator.pop(context, true);
                  }
                },
                icon: const Icon(Icons.check),
                label: const Text('Usei hoje'),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: () async {
                  // Abre o fluxo de doação
                  final ok = await doarPeca(context, peca);
                  if (ok && context.mounted) Navigator.pop(context, true);
                },
                icon: const Icon(Icons.volunteer_activism),
                label: const Text('Doar esta peça'),
              ),
              const SizedBox(height: 8),
            ],
            // Só se pode editar uma peça que ainda não foi doada
            if (peca['estado'] != 'doada')
              OutlinedButton.icon(
                onPressed: () async {
                  // Abre o ecrã de edição
                  final r = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => AddPecaScreen(peca: peca)));
                  if (r == true && context.mounted) Navigator.pop(context, true);
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar peça'),
              ),
            const SizedBox(height: 8),
            // Apagar é uma ação secundária e pede sempre confirmação.
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kDanger),
              onPressed: () async {
                // Pede confirmação antes de apagar
                final sim = await confirmar(context, titulo: 'Apagar peça?', texto: 'Esta ação não se pode desfazer.', botao: 'Apagar', perigo: true);
                if (!sim || !context.mounted) return;
                // Apaga a peça na API
                final ok = await tentar(context, () => Api.apagarPeca(id));
                if (ok && context.mounted) Navigator.pop(context, true);
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Apagar peça'),
            ),
          ]),
        ),
      ]),
    );
  }
}
