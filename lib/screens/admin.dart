import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';

// ---------------------------------------------------------------------------
// Ecrãs do administrador (RF12 a RF15): painel, conteúdo, utilizadores, categorias.
// ---------------------------------------------------------------------------

// Painel do administrador com as estatísticas
class PainelScreen extends StatelessWidget {
  const PainelScreen({super.key});

  @override
  // Desenha o ecrã
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Painel')),
      // Vai buscar as estatísticas à API
      body: CarregarLista<Map<String, dynamic>>(
        carregar: Api.estatisticas,
        construir: (context, e, recarregar) {
          // Função que desenha um cartão com um número
          Widget cartao(String titulo, String chave, IconData icone) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // Ícone do cartão
                    Icon(icone, color: kPrimary),
                    const Spacer(),
                    // Número que sobe com animação
                    ContadorAnimado((e[chave] as num?) ?? 0, estilo: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                    // Descrição do cartão
                    Text(titulo),
                  ]),
                ),
              );
          // Lista com "puxar para atualizar"
          return RefreshIndicator(
            onRefresh: recarregar,
            // Grelha de 2 colunas
            child: GridView.count(
              padding: const EdgeInsets.all(16),
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.2,
              children: [
                // Os quatro cartões do painel
                cartao('Doações concluídas', 'doacoes_concluidas', Icons.volunteer_activism),
                cartao('Peças reutilizadas', 'pecas_reutilizadas', Icons.recycling),
                cartao('Peças disponíveis', 'pecas_disponiveis', Icons.checkroom),
                cartao('Utilizadores', 'utilizadores', Icons.people_outline),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Moderação de conteúdo (RF13): doações disponíveis, com opção de remover.
// Ecrã de moderação das doações
class ConteudoScreen extends StatefulWidget {
  const ConteudoScreen({super.key});
  @override
  State<ConteudoScreen> createState() => _ConteudoScreenState();
}

// Estado do ecrã
class _ConteudoScreenState extends State<ConteudoScreen> {
  // Sobe para recarregar a lista
  int _versao = 0;

  // Desenha o ecrã
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Conteúdo')),
      body: CarregarLista<List<Map<String, dynamic>>>(
        key: ValueKey(_versao),
        // Vai buscar as doações disponíveis
        carregar: () => Api.doacoes(),
        construir: (context, lista, recarregar) {
          // Se não há doações, mostra uma mensagem
          if (lista.isEmpty) {
            return const Center(child: Text('Não há doações disponíveis.'));
          }
          return RefreshIndicator(
            onRefresh: recarregar,
            child: ListView(padding: const EdgeInsets.all(12), children: [
              // Um cartão por cada doação
              for (final d in lista)
                Card(
                  child: ListTile(
                    // Miniatura da foto
                    leading: SizedBox(width: 56, height: 56, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: FotoPeca(d['foto'] as String?))),
                    title: Text(d['titulo'] as String),
                    subtitle: Text('${d['categoria']} · de ${d['doador']}'),
                    // Botão para remover a peça
                    trailing: IconButton(
                      tooltip: 'Remover',
                      icon: Icon(Icons.delete_outline, color: kDanger),
                      onPressed: () async {
                        // Pede confirmação antes de remover
                        final sim = await confirmar(context, titulo: 'Remover "${d['titulo']}"?', texto: 'A peça deixa de existir. Esta ação não se pode desfazer.', botao: 'Remover', perigo: true);
                        if (!sim || !context.mounted) return;
                        // Apaga a peça na API e recarrega
                        final ok = await tentar(context, () => Api.apagarPeca(d['id'] as int));
                        if (ok) setState(() => _versao++);
                      },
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

/// Gestão de utilizadores (RF12): consultar, bloquear (com motivo) e remover.
// Ecrã de gestão de utilizadores
class UtilizadoresScreen extends StatefulWidget {
  const UtilizadoresScreen({super.key});
  @override
  State<UtilizadoresScreen> createState() => _UtilizadoresScreenState();
}

// Estado do ecrã
class _UtilizadoresScreenState extends State<UtilizadoresScreen> {
  int _versao = 0;

  // Executa uma ação, mostra a mensagem e recarrega a lista
  Future<void> _acao(Future<void> Function() f, String ok) async {
    final deu = await tentar(context, f);
    if (deu) {
      if (mounted) mostrarMensagem(context, ok);
      setState(() => _versao++);
    }
  }

  // Desenha o ecrã
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Utilizadores')),
      body: CarregarLista<List<Map<String, dynamic>>>(
        key: ValueKey(_versao),
        // Vai buscar a lista de utilizadores à API
        carregar: Api.utilizadores,
        construir: (context, lista, recarregar) => RefreshIndicator(
          onRefresh: recarregar,
          child: ListView(padding: const EdgeInsets.all(12), children: [
            // Um cartão por cada utilizador
            for (final u in lista)
              Card(
                child: ListTile(
                  // Ícone diferente para o administrador
                  leading: CircleAvatar(backgroundColor: kAccent, child: Icon(u['tipo'] == 'administrador' ? Icons.shield_outlined : Icons.person_outline, color: Colors.black54)),
                  title: Text('${u['nome']}'),
                  // Email e, se estiver bloqueado, o motivo
                  subtitle: Text('${u['email']}${u['bloqueado'] == true ? '\nBloqueado: ${u['motivo_bloqueio']}' : ''}'),
                  isThreeLine: u['bloqueado'] == true,
                  // No próprio utilizador mostra "Tu"; nos outros mostra um menu
                  trailing: u['id'] == Api.user?['id']
                      ? const EstadoChip('Tu')
                      : PopupMenuButton<String>(
                          // Quando se escolhe uma opção do menu
                          onSelected: (v) async {
                            final id = u['id'] as int;
                            // Bloquear: pede o motivo
                            if (v == 'bloquear') {
                              final motivo = await pedirTexto(context, titulo: 'Bloquear ${u['nome']}', etiqueta: 'Motivo do bloqueio', botao: 'Bloquear');
                              if (motivo == null || motivo.isEmpty) return;
                              await _acao(() => Api.bloquearUtilizador(id, motivo), 'Utilizador bloqueado.');
                            // Desbloquear
                            } else if (v == 'desbloquear') {
                              await _acao(() => Api.desbloquearUtilizador(id), 'Utilizador desbloqueado.');
                            // Remover: pede confirmação
                            } else if (v == 'remover') {
                              final sim = await confirmar(context, titulo: 'Remover ${u['nome']}?', texto: 'A conta, as peças e os pedidos desta pessoa são apagados. Não se pode desfazer.', botao: 'Remover', perigo: true);
                              if (sim) await _acao(() => Api.removerUtilizador(id), 'Utilizador removido.');
                            }
                          },
                          // Opções do menu (muda se o utilizador está bloqueado)
                          itemBuilder: (_) => [
                            if (u['bloqueado'] == true)
                              const PopupMenuItem(value: 'desbloquear', child: Text('Desbloquear'))
                            else
                              const PopupMenuItem(value: 'bloquear', child: Text('Bloquear')),
                            // Remover aparece sempre
                            const PopupMenuItem(value: 'remover', child: Text('Remover')),
                          ],
                        ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Gestão de categorias (RF14): inserir, consultar, alterar e remover.
// Ecrã de gestão de categorias
class CategoriasScreen extends StatefulWidget {
  const CategoriasScreen({super.key});
  @override
  State<CategoriasScreen> createState() => _CategoriasScreenState();
}

// Estado do ecrã
class _CategoriasScreenState extends State<CategoriasScreen> {
  int _versao = 0;

  // Executa uma ação, mostra a mensagem e recarrega a lista
  Future<void> _acao(Future<void> Function() f, String ok) async {
    final deu = await tentar(context, f);
    if (deu) {
      if (mounted) mostrarMensagem(context, ok);
      setState(() => _versao++);
    }
  }

  @override
  // Desenha o ecrã
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categorias')),
      // Botão para criar uma categoria
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Nova categoria'),
        onPressed: () async {
          // Pede o nome
          final nome = await pedirTexto(context, titulo: 'Nova categoria', etiqueta: 'Nome');
          if (nome == null || nome.isEmpty) return;
          // Cria a categoria na API
          await _acao(() => Api.criarCategoria(nome), 'Categoria criada.');
        },
      ),
      body: CarregarLista<List<Map<String, dynamic>>>(
        key: ValueKey(_versao),
        // Vai buscar as categorias à API
        carregar: Api.categorias,
        construir: (context, lista, recarregar) => RefreshIndicator(
          onRefresh: recarregar,
          child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
            // Um cartão por cada categoria
            for (final c in lista)
              Card(
                child: ListTile(
                  title: Text(c['nome'] as String),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    // Botão para alterar o nome
                    IconButton(
                      tooltip: 'Alterar',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () async {
                        final nome = await pedirTexto(context, titulo: 'Alterar categoria', etiqueta: 'Nome', inicial: c['nome'] as String);
                        if (nome == null || nome.isEmpty) return;
                        await _acao(() => Api.editarCategoria(c['id'] as int, nome), 'Categoria alterada.');
                      },
                    ),
                    // Botão para remover (só se não houver peças nela)
                    IconButton(
                      tooltip: 'Remover',
                      icon: Icon(Icons.delete_outline, color: kDanger),
                      onPressed: () async {
                        final sim = await confirmar(context, titulo: 'Remover "${c['nome']}"?', texto: 'Só é possível se não houver peças nesta categoria.', botao: 'Remover', perigo: true);
                        if (sim) await _acao(() => Api.apagarCategoria(c['id'] as int), 'Categoria removida.');
                      },
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
