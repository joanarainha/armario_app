import 'package:flutter/material.dart';

import '../api.dart';
import '../location.dart';
import '../zona.dart';
import '../widgets.dart';

// Ecrã "Descobrir": lista as doações dos outros utilizadores
class DescobrirScreen extends StatefulWidget {
  const DescobrirScreen({super.key});
  @override
  State<DescobrirScreen> createState() => _DescobrirScreenState();
}

// Estado do ecrã
class _DescobrirScreenState extends State<DescobrirScreen> {
  // Controlador do campo de pesquisa
  final _q = TextEditingController();
  // Verdadeiro se o filtro "perto de mim" está ligado
  bool _pertoDeMim = true;
  // Sobe para recarregar a lista
  int _versao = 0;
  // Texto pesquisado
  String _termo = '';
  (double, double)? _manual; // zona escolhida à mão (RNF03)
  // Nome da zona escolhida
  String _zonaNome = '';

  // Sensor 2: GPS. Se não houver localização, mostra todas as doações sem distância.
  // Vai buscar as doações à API
  Future<List<Map<String, dynamic>>> _carregar() async {
    // Latitude e longitude (podem não existir)
    double? lat, lng;
    // Se escolheu uma zona à mão, usa-a
    if (_pertoDeMim && _manual != null) {
      lat = _manual!.$1;
      lng = _manual!.$2;
    // Senão tenta o GPS
    } else if (_pertoDeMim) {
      try {
        // Lê a posição do GPS
        final p = await posicaoAtual();
        lat = p.latitude;
        lng = p.longitude;
      // Se falhar, avisa e mostra todas as doações
      } catch (e) {
        if (mounted) mostrarMensagem(context, '$e Mostramos todas as doações.');
      }
    }
    // Pede as doações com pesquisa e distância (10 km)
    return Api.doacoes(q: _termo, lat: lat, lng: lng, raioKm: 10);
  }

  @override
  // Desenha o ecrã
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Descobrir')),
      body: Column(children: [
        // Campo de pesquisa
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: TextField(
            controller: _q,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(hintText: 'Procurar peças', prefixIcon: Icon(Icons.search)),
            // Ao submeter, guarda o termo e recarrega
            onSubmitted: (v) => setState(() {
              _termo = v.trim();
              _versao++;
            }),
          ),
        ),
        // Interruptor "só perto de mim"
        SwitchListTile(
          dense: true,
          title: const Text('Só perto de mim (10 km)'),
          subtitle: Text(_manual == null ? 'A usar o GPS' : 'Zona: $_zonaNome'),
          value: _pertoDeMim,
          onChanged: (v) => setState(() {
            _pertoDeMim = v;
            _versao++;
          }),
        ),
        // Botões para escolher a zona à mão
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            TextButton.icon(
              // Abre a lista de zonas
              onPressed: () async {
                final z = await escolherZona(context);
                if (z == null) return;
                // Descobre o nome da zona escolhida
                final nome = zonas.entries.firstWhere((e) => e.value == z).key;
                setState(() {
                  _manual = z;
                  _zonaNome = nome;
                  _pertoDeMim = true;
                  _versao++;
                });
              },
              icon: const Icon(Icons.edit_location_alt_outlined),
              label: const Text('Escolher zona'),
            ),
            // Se há zona escolhida, mostra o botão para voltar ao GPS
            if (_manual != null)
              TextButton(
                onPressed: () => setState(() {
                  _manual = null;
                  _versao++;
                }),
                child: const Text('Usar o GPS'),
              ),
          ]),
        ),
        // A lista ocupa o espaço restante
        Expanded(
          child: CarregarLista<List<Map<String, dynamic>>>(
            key: ValueKey(_versao),
            carregar: _carregar,
            construir: (context, lista, recarregar) {
              // Se não há resultados, mostra uma mensagem
              if (lista.isEmpty) {
                return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Não há doações com estes filtros. Experimenta desligar "Só perto de mim".', textAlign: TextAlign.center)));
              }
              // Lista com "puxar para atualizar"
              return RefreshIndicator(
                onRefresh: recarregar,
                child: ListView(padding: const EdgeInsets.all(12), children: [
                  // Um cartão por doação, com animação de entrada
                  for (final (i, d) in lista.indexed)
                    Aparecer(
                      indice: i,
                      child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        // Miniatura da foto
                        leading: SizedBox(width: 56, height: 56, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: FotoPeca(d['foto'] as String?, heroTag: 'doacao-${d['id']}'))),
                        title: Text(d['titulo'] as String),
                        // Categoria, tamanho e distância
                        subtitle: Text('${d['categoria']} · Tamanho ${d['tamanho']}${d['distancia_km'] != null ? ' · a ${d['distancia_km']} km' : ''}'),
                        trailing: const Icon(Icons.chevron_right),
                        // Ao tocar, abre o detalhe da doação
                        onTap: () async {
                          final pediu = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => DoacaoDetalheScreen(doacao: d)));
                          // Se pediu a peça, recarrega a lista
                          if (pediu == true) setState(() => _versao++);
                        },
                      ),
                    ),
                    ),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

// Ecrã de detalhe de uma doação
class DoacaoDetalheScreen extends StatelessWidget {
  // Dados da doação recebidos do ecrã anterior
  final Map<String, dynamic> doacao;
  const DoacaoDetalheScreen({super.key, required this.doacao});

  // Desenha o ecrã
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(doacao['titulo'] as String)),
      body: ListView(children: [
        // Foto grande (animação Hero)
        FotoPeca(doacao['foto'] as String?, height: 280, heroTag: 'doacao-${doacao['id']}'),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Nome do doador
            Text('Doada por ${doacao['doador']}', style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('Categoria: ${doacao['categoria']}'),
            Text('Tamanho: ${doacao['tamanho']}'),
            Text('Conservação: ${doacao['estado_conservacao']}'),
            // Só mostra a distância se existir
            if (doacao['distancia_km'] != null) Text('Distância: ${doacao['distancia_km']} km (aproximada)'),
            if ((doacao['descricao'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 12),
              Text(doacao['descricao'] as String),
            ],
            const SizedBox(height: 24),
            // Botão para pedir a peça
            FilledButton.icon(
              onPressed: () async {
                // Envia o pedido à API
                final ok = await tentar(context, () => Api.pedir(doacao['id'] as int));
                // Se correu bem, avisa e volta atrás
                if (ok && context.mounted) {
                  mostrarMensagem(context, 'Pedido enviado. Acompanha-o no separador Pedidos.');
                  Navigator.pop(context, true);
                }
              },
              icon: const Icon(Icons.favorite_border),
              label: const Text('Pedir esta peça'),
            ),
          ]),
        ),
      ]),
    );
  }
}
