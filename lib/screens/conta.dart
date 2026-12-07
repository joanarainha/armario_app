import 'package:flutter/material.dart';

import '../api.dart';
import '../config.dart';
import '../widgets.dart';
import 'perfil.dart';

// Ecrã da conta: mostra os dados, o perfil, as permissões e deixa terminar sessão
class ContaScreen extends StatefulWidget {
  // Função chamada ao terminar sessão
  final VoidCallback onLogout;
  const ContaScreen({super.key, required this.onLogout});
  @override
  State<ContaScreen> createState() => _ContaScreenState();
}

class _ContaScreenState extends State<ContaScreen> {
  // Atalho para a função de terminar sessão
  VoidCallback get onLogout => widget.onLogout;

  // Abre um ecrã e redesenha ao voltar (o nome pode ter mudado)
  Future<void> _abrir(Widget ecra) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ecra));
    if (mounted) setState(() {});
  }

  @override
  // Desenha o ecrã
  Widget build(BuildContext context) {
    // Dados do utilizador com sessão
    final u = Api.user ?? {};
    // Estrutura base do ecrã
    return Scaffold(
      // Barra de topo
      appBar: AppBar(title: const Text('Conta')),
      // Lista com scroll
      body: ListView(padding: const EdgeInsets.all(16), children: [
        // Avatar com um ícone de pessoa
        const CircleAvatar(radius: 36, backgroundColor: kAccent, child: Icon(Icons.person, size: 40, color: Colors.black54)),
        const SizedBox(height: 12),
        // Nome do utilizador
        Text('${u['nome'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        // Email do utilizador
        Text('${u['email'] ?? ''}', textAlign: TextAlign.center),
        // Se for admin, mostra uma etiqueta
        if (Api.isAdmin) ...[
          const SizedBox(height: 8),
          const Center(child: EstadoChip('Administrador')),
        ],
        const SizedBox(height: 16),
        // Opções da conta (como no Figma)
        Card(child: ListTile(leading: const Icon(Icons.person_outline), title: const Text('Editar perfil'), subtitle: const Text('Nome e email'), trailing: const Icon(Icons.chevron_right), onTap: () => _abrir(const EditarPerfilScreen()))),
        Card(child: ListTile(leading: const Icon(Icons.lock_outline), title: const Text('Alterar palavra-passe'), subtitle: const Text('Pelo menos 8 caracteres'), trailing: const Icon(Icons.chevron_right), onTap: () => _abrir(const AlterarPalavraPasseScreen()))),
        Card(child: ListTile(leading: const Icon(Icons.settings_outlined), title: const Text('Permissões'), subtitle: const Text('Câmara e localização'), trailing: const Icon(Icons.chevron_right), onTap: () => _abrir(const PermissoesScreen()))),
        const SizedBox(height: 24),
        // Botão de terminar sessão
        FilledButton.tonalIcon(
          onPressed: () async {
            // Pergunta primeiro se quer mesmo sair
            final sim = await confirmar(context, titulo: 'Terminar sessão?', texto: 'Vais ter de entrar outra vez.', botao: 'Terminar sessão');
            // Se disse que sim, termina a sessão
            if (sim) onLogout();
          },
          icon: const Icon(Icons.logout),
          label: const Text('Terminar sessão'),
        ),
        const SizedBox(height: 24),
        // Mostra o endereço do servidor (útil para testar)
        Text('Servidor: $apiBase', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ]),
    );
  }
}
