import 'package:flutter/material.dart';

import '../api.dart';
import 'admin.dart';
import 'armario.dart';
import 'conta.dart';
import 'descobrir.dart';
import 'doar.dart';
import 'pedidos.dart';

// Ecrã inicial com a barra de navegação em baixo
class HomeScreen extends StatefulWidget {
  // Função chamada ao terminar sessão
  final VoidCallback onLogout;
  const HomeScreen({super.key, required this.onLogout});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

// Estado do ecrã
class _HomeScreenState extends State<HomeScreen> {
  // Separador atual (0 = o primeiro)
  int _i = 0;

  // Desenha o ecrã
  @override
  Widget build(BuildContext context) {
    // Verdadeiro se o utilizador é administrador
    final admin = Api.isAdmin;
    // Ecrã da conta (igual para os dois tipos de utilizador)
    final conta = ContaScreen(key: const ValueKey('conta'), onLogout: widget.onLogout);
    // O administrador vê o painel de gestão; o utilizador vê o armário e as doações.
    // Os separadores recarregam os dados sempre que se volta a eles.
    // Lista de ecrãs: uns para o admin, outros para o utilizador
    final paginas = admin
        ? <Widget>[
            const PainelScreen(key: ValueKey('painel')),
            const ConteudoScreen(key: ValueKey('conteudo')),
            const UtilizadoresScreen(key: ValueKey('utilizadores')),
            const CategoriasScreen(key: ValueKey('categorias')),
            conta,
          ]
        : <Widget>[
            const ArmarioScreen(key: ValueKey('armario')),
            const DoarScreen(key: ValueKey('doar')),
            const DescobrirScreen(key: ValueKey('descobrir')),
            const PedidosScreen(key: ValueKey('pedidos')),
            conta,
          ];
    // Botões da barra de navegação, também diferentes para cada tipo
    final destinos = admin
        ? const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Painel'),
            NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2), label: 'Conteúdo'),
            NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Utilizadores'),
            NavigationDestination(icon: Icon(Icons.category_outlined), selectedIcon: Icon(Icons.category), label: 'Categorias'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Conta'),
          ]
        : const [
            NavigationDestination(icon: Icon(Icons.checkroom_outlined), selectedIcon: Icon(Icons.checkroom), label: 'Armário'),
            NavigationDestination(icon: Icon(Icons.volunteer_activism_outlined), selectedIcon: Icon(Icons.volunteer_activism), label: 'Doar'),
            NavigationDestination(icon: Icon(Icons.search), label: 'Descobrir'),
            NavigationDestination(icon: Icon(Icons.assignment_outlined), selectedIcon: Icon(Icons.assignment), label: 'Pedidos'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Conta'),
          ];
    // Estrutura base do ecrã
    return Scaffold(
      body: SafeArea(
        // Anima a troca de separador
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          // Efeito: desvanece e desliza um pouco
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(position: Tween<Offset>(begin: const Offset(0.03, 0), end: Offset.zero).animate(anim), child: child),
          ),
          // Mostra o ecrã do separador escolhido
          child: KeyedSubtree(key: ValueKey(_i), child: paginas[_i]),
        ),
      ),
      // Barra de navegação em baixo
      bottomNavigationBar: NavigationBar(
        // Separador selecionado
        selectedIndex: _i,
        // Ao tocar num separador, muda e redesenha
        onDestinationSelected: (v) => setState(() => _i = v),
        // Botões da barra
        destinations: destinos,
      ),
    );
  }
}
