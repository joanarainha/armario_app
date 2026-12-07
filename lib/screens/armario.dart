import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';
import 'add_peca.dart';
import 'peca_detalhe.dart';

// Ecrã "O meu armário": mostra as peças do utilizador
class ArmarioScreen extends StatefulWidget {
  const ArmarioScreen({super.key});
  @override
  State<ArmarioScreen> createState() => _ArmarioScreenState();
}

// Estado do ecrã
class _ArmarioScreenState extends State<ArmarioScreen> {
  // Categoria escolhida no filtro (null = todas)
  int? _cat;
  bool _esquecidas = false; // RF04: peças sem uso há mais de 90 dias
  // Sobe de cada vez que é preciso recarregar a lista
  int _versao = 0;

  // Vai buscar as categorias e as peças à API
  Future<Map<String, dynamic>> _carregar() async => {
        'cats': await Api.categorias(),
        'pecas': await Api.pecas(categoriaId: _cat, esquecidas: _esquecidas),
      };

  // Abre o ecrã de nova peça e recarrega se foi guardada
  Future<void> _nova() async {
    final r = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AddPecaScreen()));
    // Se guardou uma peça, muda a versão para recarregar
    if (r == true) setState(() => _versao++);
  }

  @override
  // Desenha o ecrã
  Widget build(BuildContext context) {
    return Scaffold(
      // Barra de topo
      appBar: AppBar(title: const Text('O meu armário')),
      // Botão flutuante para adicionar uma peça
      floatingActionButton: FloatingActionButton.extended(onPressed: _nova, icon: const Icon(Icons.add_a_photo), label: const Text('Nova peça')),
      // Carrega os dados e mostra "a carregar" ou erro automaticamente
      body: CarregarLista<Map<String, dynamic>>(
        // A chave muda quando o filtro muda, para recarregar
        key: ValueKey('$_cat-$_esquecidas-$_versao'),
        carregar: _carregar,
        // Desenha o conteúdo quando os dados chegam
        construir: (context, d, recarregar) {
          // Lista de categorias
          final cats = d['cats'] as List<Map<String, dynamic>>;
          // Lista de peças
          final pecas = d['pecas'] as List<Map<String, dynamic>>;
          // Filtros em cima e a grelha por baixo
          return Column(children: [
            SizedBox(
              height: 52,
              // Lista horizontal de filtros
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    // Filtro "Todas"
                    child: ChoiceChip(label: const Text('Todas'), selected: _cat == null && !_esquecidas, onSelected: (_) => setState(() {
                      _cat = null;
                      _esquecidas = false;
                    })),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    // Filtro "Esquecidas" (sem uso há mais de 90 dias)
                    child: ChoiceChip(label: const Text('Esquecidas'), selected: _esquecidas, onSelected: (_) => setState(() {
                      _cat = null;
                      _esquecidas = true;
                    })),
                  ),
                  // Um filtro por cada categoria
                  for (final c in cats)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(label: Text(c['nome'] as String), selected: _cat == c['id'], onSelected: (_) => setState(() {
                        _cat = c['id'] as int;
                        _esquecidas = false;
                      })),
                    ),
                ],
              ),
            ),
            // A grelha ocupa o espaço que sobra
            Expanded(
              // Se não há peças mostra uma mensagem
              child: pecas.isEmpty
                  ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_esquecidas ? 'Não tens peças esquecidas (sem uso há mais de 90 dias).' : 'Ainda não tens peças aqui. Toca em "Nova peça" para fotografar a primeira.', textAlign: TextAlign.center)))
                  // Senão mostra a grelha, com "puxar para atualizar"
                  : RefreshIndicator(
                      onRefresh: recarregar,
                      // Grelha de peças
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.78),
                        itemCount: pecas.length,
                        // Cada cartão aparece com animação, um a seguir ao outro
                        itemBuilder: (_, i) => Aparecer(indice: i, child: _CartaoPeca(peca: pecas[i], aoVoltar: () => setState(() => _versao++))),
                      ),
                    ),
            ),
          ]);
        },
      ),
    );
  }
}

// Cartão de uma peça na grelha
class _CartaoPeca extends StatelessWidget {
  final Map<String, dynamic> peca;
  final VoidCallback aoVoltar;
  const _CartaoPeca({required this.peca, required this.aoVoltar});

  @override
  Widget build(BuildContext context) {
    // Cartão com cantos redondos
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // Ao tocar abre o detalhe da peça
        onTap: () async {
          final alterou = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => PecaDetalheScreen(peca: peca)));
          // Se a peça foi alterada, recarrega a lista
          if (alterou == true) aoVoltar();
        },
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Foto da peça (com animação Hero para o detalhe)
          Expanded(child: SizedBox(width: double.infinity, child: FotoPeca(peca['foto'] as String?, heroTag: 'peca-${peca['id']}'))),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Título, tamanho e estado
              Text(peca['titulo'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('Tamanho ${peca['tamanho']}', style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 6),
              EstadoChip(estadosPeca[peca['estado']] ?? '${peca['estado']}'),
            ]),
          ),
        ]),
      ),
    );
  }
}
