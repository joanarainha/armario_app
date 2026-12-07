import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';

// Ecrã de login e de registo
class LoginScreen extends StatefulWidget {
  // Função chamada quando o login corre bem
  final VoidCallback onLogin;
  const LoginScreen({super.key, required this.onLogin});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

// Estado do ecrã
class _LoginScreenState extends State<LoginScreen> {
  // Controladores dos campos de texto
  final _nome = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  // Verdadeiro quando o ecrã está em modo "criar conta"
  bool _registo = false;
  // Verdadeiro enquanto espera pela API
  bool _a = false;

  // Envia os dados à API
  Future<void> _enviar() async {
    // Mostra o círculo de carregamento
    setState(() => _a = true);
    // Faz registo ou login conforme o modo
    final ok = await tentar(context, () => _registo ? Api.registo(_nome.text, _email.text, _pass.text) : Api.login(_email.text, _pass.text));
    // Esconde o círculo de carregamento
    if (mounted) setState(() => _a = false);
    // Se correu bem, avisa a app para abrir o ecrã inicial
    if (ok) widget.onLogin();
  }

  @override
  // Desenha o ecrã
  Widget build(BuildContext context) {
    // Estrutura base do ecrã
    return Scaffold(
      // Evita as zonas do telemóvel (barra de estado)
      body: SafeArea(
        child: Center(
          // Permite fazer scroll se o teclado tapar o ecrã
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              // Largura máxima do formulário
              constraints: const BoxConstraints(maxWidth: 420),
              // Coluna com os elementos, um por baixo do outro
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // Animação do logo: cresce com um pequeno efeito elástico
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.6, end: 1),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.elasticOut,
                  builder: (context, v, child) => Transform.scale(scale: v, child: child),
                  // Logo da app
                  child: Image.asset('assets/logo.png', height: 96),
                ),
                const SizedBox(height: 8),
                // Título
                const Text('Armário Consciente', textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                // Frase de apresentação
                const Text('Dá uma segunda vida à roupa que já não usas.', textAlign: TextAlign.center),
                const SizedBox(height: 28),
                // O campo do nome só aparece no modo registo
                if (_registo) ...[
                  TextField(controller: _nome, decoration: const InputDecoration(labelText: 'Nome')),
                  const SizedBox(height: 12),
                ],
                // Campo do email
                TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 12),
                // Campo da palavra-passe
                TextField(
                  controller: _pass,
                  // Esconde os caracteres
                  obscureText: true,
                  decoration: InputDecoration(labelText: 'Palavra-passe', helperText: _registo ? 'Pelo menos 8 caracteres' : null),
                  // Carregar em Enter também envia
                  onSubmitted: (_) => _enviar(),
                ),
                const SizedBox(height: 20),
                // Botão principal
                FilledButton(
                  // Fica desativado enquanto espera
                  onPressed: _a ? null : _enviar,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    // Mostra um círculo a rodar ou o texto do botão
                    child: _a ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(_registo ? 'Criar conta' : 'Entrar'),
                  ),
                ),
                // Botão para alternar entre entrar e registar
                TextButton(
                  // Troca o modo e redesenha o ecrã
                  onPressed: () => setState(() => _registo = !_registo),
                  child: Text(_registo ? 'Já tenho conta. Entrar' : 'Ainda não tenho conta. Registar'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
