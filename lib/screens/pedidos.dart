import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';

/// Frase que diz à pessoa o que acontece a seguir (heurística "visibilidade do estado").
// Devolve a frase sobre o que acontece a seguir, conforme o estado
String proximoPasso(Map<String, dynamic> p, {required bool souDoador}) {
  // Estado do pedido
  final estado = p['estado'];
  // A outra pessoa (recetor, se for o doador; senão o doador)
  final outro = souDoador ? p['recetor'] : p['doador'];
  // Já confirmou a entrega?
  final entrega = p['entrega_confirmada'] == true;
  // Já confirmou a receção?
  final rececao = p['rececao_confirmada'] == true;
  // Escolhe a frase conforme o estado
  switch (estado) {
    case 'pendente':
      return souDoador ? 'Aceita ou recusa este pedido.' : 'À espera que $outro responda ao teu pedido.';
    case 'aceite':
      if (souDoador) {
        return entrega ? 'Entrega confirmada. À espera que $outro confirme a receção.' : 'Combina a entrega com $outro e confirma quando a peça sair das tuas mãos.';
      }
      return rececao ? 'Receção confirmada. À espera que $outro confirme a entrega.' : 'Combina a entrega com $outro e confirma quando receberes a peça.';
    case 'recusado':
      return 'Este pedido foi recusado.';
    case 'concluido':
      return 'Doação concluída. Obrigada por dar uma segunda vida a esta peça!';
  }
  return '';
}

// Converte a data da API (aaaa-mm-dd) para dd/mm/aaaa
String _data(String? d) {
  if (d == null || d.length < 10) return '';
  return '${d.substring(8, 10)}/${d.substring(5, 7)}/${d.substring(0, 4)}';
}

// Ecrã "Pedidos" com dois separadores
class PedidosScreen extends StatelessWidget {
  const PedidosScreen({super.key});
  @override
  Widget build(BuildContext context) {
    // Controla os dois separadores
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        // Barra de topo
        appBar: AppBar(
          title: const Text('Pedidos'),
          // Separadores: pedidos feitos e pedidos recebidos
          bottom: const TabBar(tabs: [Tab(text: 'Os meus pedidos'), Tab(text: 'Recebidos')]),
        ),
        // Conteúdo de cada separador
        body: const TabBarView(children: [_ListaPedidos(tipo: 'feitos'), _ListaPedidos(tipo: 'recebidos')]),
      ),
    );
  }
}

// Lista de pedidos de um tipo (feitos ou recebidos)
class _ListaPedidos extends StatefulWidget {
  final String tipo;
  const _ListaPedidos({required this.tipo});
  @override
  State<_ListaPedidos> createState() => _ListaPedidosState();
}

// Estado do ecrã
class _ListaPedidosState extends State<_ListaPedidos> {
  // Sobe para recarregar a lista
  int _versao = 0;

  @override
  Widget build(BuildContext context) {
    // Verdadeiro se esta lista é dos pedidos recebidos (sou o doador)
    final souDoador = widget.tipo == 'recebidos';
    // Carrega os pedidos da API
    return CarregarLista<List<Map<String, dynamic>>>(
      key: ValueKey(_versao),
      carregar: () => Api.pedidos(widget.tipo),
      construir: (context, lista, recarregar) {
        // Se não há pedidos, mostra uma mensagem
        if (lista.isEmpty) {
          return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(souDoador ? 'Ainda ninguém pediu as tuas peças.' : 'Ainda não fizeste pedidos. Procura peças no separador Descobrir.', textAlign: TextAlign.center)));
        }
        // Lista com "puxar para atualizar"
        return RefreshIndicator(
          onRefresh: recarregar,
          child: ListView(padding: const EdgeInsets.all(12), children: [
            // Um cartão por cada pedido
            for (final p in lista) _CartaoPedido(pedido: p, souDoador: souDoador, aoMudar: () => setState(() => _versao++)),
          ]),
        );
      },
    );
  }
}

// Cartão de um pedido
class _CartaoPedido extends StatelessWidget {
  final Map<String, dynamic> pedido;
  final bool souDoador;
  final VoidCallback aoMudar;
  const _CartaoPedido({required this.pedido, required this.souDoador, required this.aoMudar});

  // Executa uma ação e, se correu bem, mostra a mensagem e recarrega a lista
  Future<void> _acao(BuildContext context, Future<void> Function() f, [String? ok]) async {
    final deu = await tentar(context, f);
    if (deu) {
      if (ok != null && context.mounted) mostrarMensagem(context, ok);
      aoMudar();
    }
  }

  @override
  // Desenha o cartão
  Widget build(BuildContext context) {
    final id = pedido['id'] as int;
    final estado = pedido['estado'] as String;
    final outro = souDoador ? pedido['recetor'] : pedido['doador'];
    // Lista de botões que dependem do estado
    final botoes = <Widget>[];

    // Doador com pedido pendente: pode aceitar ou recusar
    if (souDoador && estado == 'pendente') {
      botoes.addAll([
        FilledButton(onPressed: () => _acao(context, () => Api.responder(id, 'aceite'), 'Pedido aceite.'), child: const Text('Aceitar')),
        OutlinedButton(onPressed: () => _acao(context, () => Api.responder(id, 'recusado'), 'Pedido recusado.'), child: const Text('Recusar')),
      ]);
    }
    // Doador com pedido aceite: pode confirmar a entrega
    if (souDoador && estado == 'aceite' && pedido['entrega_confirmada'] != true) {
      botoes.add(FilledButton(onPressed: () => _acao(context, () => Api.confirmarEntrega(id), 'Entrega confirmada.'), child: const Text('Confirmar entrega')));
    }
    // Recetor com pedido pendente: pode cancelar
    if (!souDoador && estado == 'pendente') {
      botoes.add(OutlinedButton(
        onPressed: () async {
          final sim = await confirmar(context, titulo: 'Cancelar pedido?', texto: 'O pedido deixa de existir.', botao: 'Cancelar pedido', perigo: true);
          if (sim && context.mounted) await _acao(context, () => Api.cancelarPedido(id), 'Pedido cancelado.');
        },
        child: const Text('Cancelar pedido'),
      ));
    }
    // Recetor com pedido aceite: pode confirmar a receção
    if (!souDoador && estado == 'aceite' && pedido['rececao_confirmada'] != true) {
      botoes.add(FilledButton(
        onPressed: () async {
          final sim = await confirmar(context, titulo: 'Confirmar receção?', texto: 'Confirma só depois de teres a peça contigo.', botao: 'Confirmar');
          if (sim && context.mounted) await _acao(context, () => Api.confirmarRececao(id), 'Receção confirmada.');
        },
        child: const Text('Confirmar receção'),
      ));
    }

    // Desenha o cartão
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            // Nome da peça e estado
            Expanded(child: Text(pedido['peca_titulo'] as String, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            EstadoChip(estadosPedido[estado] ?? estado),
          ]),
          const SizedBox(height: 4),
          // Quem pediu ou quem doou, e a data
          Text('${souDoador ? 'Pedido por' : 'Doada por'} $outro · ${_data(pedido['data'] as String?)}', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 10),
          // Caixa com o próximo passo
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(8)),
            child: Text(proximoPasso(pedido, souDoador: souDoador)),
          ),
          // Mostra os botões, se houver
          if (botoes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: botoes),
          ],
        ]),
      ),
    );
  }
}
