import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../widgets.dart';

// Ecrã "Editar perfil": muda o nome e o email
class EditarPerfilScreen extends StatefulWidget {
  const EditarPerfilScreen({super.key});
  @override
  State<EditarPerfilScreen> createState() => _EditarPerfilScreenState();
}

class _EditarPerfilScreenState extends State<EditarPerfilScreen> {
  // Campos já preenchidos com os dados atuais
  final _nome = TextEditingController(text: '${Api.user?['nome'] ?? ''}');
  final _email = TextEditingController(text: '${Api.user?['email'] ?? ''}');
  bool _a = false;

  Future<void> _guardar() async {
    setState(() => _a = true);
    final ok = await tentar(context, () => Api.editarPerfil(_nome.text, _email.text));
    if (mounted) setState(() => _a = false);
    if (ok && mounted) {
      mostrarMensagem(context, 'Perfil atualizado.');
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Editar perfil')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _nome, decoration: const InputDecoration(labelText: 'Nome', prefixIcon: Icon(Icons.person_outline))),
        const SizedBox(height: 16),
        TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline))),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _a ? null : _guardar,
          icon: const Icon(Icons.check),
          label: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_a ? 'A guardar...' : 'Guardar alterações')),
        ),
      ]),
    );
  }
}

// Ecrã "Alterar palavra-passe"
class AlterarPalavraPasseScreen extends StatefulWidget {
  const AlterarPalavraPasseScreen({super.key});
  @override
  State<AlterarPalavraPasseScreen> createState() => _AlterarPalavraPasseScreenState();
}

class _AlterarPalavraPasseScreenState extends State<AlterarPalavraPasseScreen> {
  final _atual = TextEditingController();
  final _nova = TextEditingController();
  final _repetir = TextEditingController();
  bool _a = false;

  Future<void> _guardar() async {
    // Confirma que a nova palavra-passe foi escrita igual duas vezes
    if (_nova.text != _repetir.text) {
      mostrarMensagem(context, 'As palavras-passe novas não são iguais.');
      return;
    }
    setState(() => _a = true);
    final ok = await tentar(context, () => Api.alterarPalavraPasse(_atual.text, _nova.text));
    if (mounted) setState(() => _a = false);
    if (ok && mounted) {
      mostrarMensagem(context, 'Palavra-passe alterada.');
      Navigator.pop(context, true);
    }
  }

  // Campo de palavra-passe (texto escondido)
  Widget _campo(TextEditingController c, String label, {String? ajuda}) => TextField(
        controller: c,
        obscureText: true,
        decoration: InputDecoration(labelText: label, helperText: ajuda, prefixIcon: const Icon(Icons.lock_outline)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alterar palavra-passe')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _campo(_atual, 'Palavra-passe atual'),
        const SizedBox(height: 16),
        _campo(_nova, 'Nova palavra-passe', ajuda: 'Pelo menos 8 caracteres'),
        const SizedBox(height: 16),
        _campo(_repetir, 'Repetir a nova palavra-passe'),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _a ? null : _guardar,
          icon: const Icon(Icons.check),
          label: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_a ? 'A guardar...' : 'Guardar palavra-passe')),
        ),
      ]),
    );
  }
}

// Ecrã "Permissões": câmara e localização
class PermissoesScreen extends StatefulWidget {
  const PermissoesScreen({super.key});
  @override
  State<PermissoesScreen> createState() => _PermissoesScreenState();
}

class _PermissoesScreenState extends State<PermissoesScreen> {
  bool _camera = false;
  bool _local = false;

  @override
  void initState() {
    super.initState();
    _ler();
  }

  // Lê o estado atual das duas permissões
  Future<void> _ler() async {
    final p = await SharedPreferences.getInstance();
    final l = await Geolocator.checkPermission();
    if (!mounted) return;
    setState(() {
      _camera = p.getBool('camera_ok') ?? false;
      _local = l == LocationPermission.always || l == LocationPermission.whileInUse;
    });
  }

  // Câmara: ligar pede a permissão; desligar abre as definições do telemóvel
  Future<void> _mudarCamera(bool v) async {
    if (v) {
      await pedirPermissaoCamara(context);
    } else {
      final p = await SharedPreferences.getInstance();
      await p.setBool('camera_ok', false);
      await Geolocator.openAppSettings();
    }
    _ler();
  }

  // Localização: ligar pede a permissão; desligar abre as definições
  Future<void> _mudarLocal(bool v) async {
    if (v) {
      await Geolocator.requestPermission();
    } else {
      await Geolocator.openAppSettings();
    }
    _ler();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Permissões')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: SwitchListTile(secondary: const Icon(Icons.photo_camera_outlined), title: const Text('Câmara'), subtitle: const Text('Para fotografar as tuas peças'), value: _camera, onChanged: _mudarCamera)),
        const SizedBox(height: 8),
        Card(child: SwitchListTile(secondary: const Icon(Icons.place_outlined), title: const Text('Localização'), subtitle: const Text('Para ver doações perto de ti'), value: _local, onChanged: _mudarLocal)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFEF8E0), borderRadius: BorderRadius.circular(8)),
          child: const Text('Sem estas permissões podes escolher a foto na galeria e a zona à mão. Podes mudar isto nas definições do telemóvel.', style: TextStyle(color: Color(0xFF6A5308))),
        ),
      ]),
    );
  }
}
