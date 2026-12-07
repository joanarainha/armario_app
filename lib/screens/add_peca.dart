// Para usar o tipo Uint8List (bytes da foto)
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
// Plugin da câmara e galeria
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../widgets.dart';

// Tamanhos disponíveis
const tamanhos = ['XS', 'S', 'M', 'L', 'XL', '34', '36', '38', '40', '42', '44', 'Único'];
// Estados de conservação disponíveis
const conservacoes = ['Novo', 'Muito bom estado', 'Bom estado', 'Usado'];

// Ecrã para adicionar ou editar uma peça
class AddPecaScreen extends StatefulWidget {
  /// Se vier uma peça, o ecrã edita-a (RF02); senão cria uma nova.
  final Map<String, dynamic>? peca;
  const AddPecaScreen({super.key, this.peca});
  @override
  State<AddPecaScreen> createState() => _AddPecaScreenState();
}

// Estado do ecrã
class _AddPecaScreenState extends State<AddPecaScreen> {
  // Controladores dos campos de texto
  final _titulo = TextEditingController();
  final _descricao = TextEditingController();
  // Categorias vindas da API
  List<Map<String, dynamic>> _cats = [];
  // Categoria escolhida
  int? _cat;
  String? _tamanho;
  String? _conservacao;
  // Foto escolhida
  XFile? _foto;
  // Bytes da foto, para mostrar a pré-visualização
  Uint8List? _bytes;
  // Verdadeiro enquanto está a guardar
  bool _a = false;

  // Verdadeiro se está a editar (e não a criar)
  bool get _edita => widget.peca != null;

  @override
  // Corre quando o ecrã abre
  void initState() {
    super.initState();
    // Se estiver a editar, preenche os campos com os dados da peça
    final p = widget.peca;
    if (p != null) {
      _titulo.text = p['titulo'] as String;
      _descricao.text = (p['descricao'] as String?) ?? '';
      _cat = p['categoria_id'] as int?;
      _tamanho = p['tamanho'] as String?;
      _conservacao = p['estado_conservacao'] as String?;
    }
    // Vai buscar as categorias à API
    Api.categorias().then((c) {
      if (mounted) setState(() => _cats = c);
    }).catchError((e) {
      if (mounted) mostrarMensagem(context, '$e');
    });
  }

  // Sensor 1 do projeto: a câmara. A foto é reduzida para ficar abaixo de 1 MB (RNF05).
  // Abre a câmara ou a galeria
  Future<void> _tirar(ImageSource origem) async {
    // Na câmara, primeiro pede a permissão (Figma: Camera permission)
    if (origem == ImageSource.camera && !await pedirPermissaoCamara(context)) return;
    try {
      // Tira ou escolhe a foto, reduzida para ficar abaixo de 1 MB
      final f = await ImagePicker().pickImage(source: origem, maxWidth: 1024, maxHeight: 1024, imageQuality: 70);
      // Se cancelou, não faz nada
      if (f == null) return;
      // Lê os bytes para mostrar a foto
      final b = await f.readAsBytes();
      // Guarda a foto e redesenha o ecrã
      setState(() {
        _foto = f;
        _bytes = b;
      });
    // Se falhou (por ex. sem permissão), avisa
    } catch (e) {
      if (mounted) mostrarMensagem(context, 'Não foi possível abrir a câmara ou a galeria.');
    }
  }

  // Guarda a peça
  Future<void> _guardar() async {
    // Confirma que os campos obrigatórios estão preenchidos
    if (_titulo.text.trim().isEmpty || _cat == null || _tamanho == null || _conservacao == null) {
      mostrarMensagem(context, 'Preenche o título, a categoria, o tamanho e o estado.');
      return;
    }
    // Mostra o estado "a guardar"
    setState(() => _a = true);
    // Dados a enviar à API
    final campos = {
      'titulo': _titulo.text.trim(),
      'categoria_id': '$_cat',
      'tamanho': _tamanho!,
      'estado_conservacao': _conservacao!,
      'descricao': _descricao.text.trim(),
    };
    // Edita ou cria conforme o caso
    final ok = await tentar(context, () async {
      if (_edita) {
        await Api.atualizarPeca(widget.peca!['id'] as int, campos, _foto);
      } else {
        await Api.criarPeca(campos, _foto);
      }
    });
    // Deixa de mostrar "a guardar"
    if (mounted) setState(() => _a = false);
    // Se correu bem, avisa e volta ao ecrã anterior
    if (ok && mounted) {
      mostrarMensagem(context, _edita ? 'Peça atualizada.' : 'Peça guardada no armário.');
      Navigator.pop(context, true);
    }
  }

  @override
  // Desenha o ecrã
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_edita ? 'Editar peça' : 'Nova peça')),
      // Lista com scroll
      body: ListView(padding: const EdgeInsets.all(16), children: [
        // Caixa da pré-visualização da foto
        Container(
          height: 200,
          decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(12)),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          // Mostra a foto nova, a antiga ou um ícone
          child: _bytes != null
              ? Image.memory(_bytes!, fit: BoxFit.cover, width: double.infinity, height: 200)
              : (_edita && widget.peca!['foto'] != null)
                  ? FotoPeca(widget.peca!['foto'] as String?, height: 200)
                  : const Icon(Icons.checkroom, size: 56, color: Colors.black45),
        ),
        const SizedBox(height: 8),
        // Botões da câmara e da galeria
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: () => _tirar(ImageSource.camera), icon: const Icon(Icons.photo_camera), label: const Text('Câmara'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(onPressed: () => _tirar(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text('Galeria'))),
        ]),
        const SizedBox(height: 16),
        // Campo do título
        TextField(controller: _titulo, decoration: const InputDecoration(labelText: 'Título (ex.: Casaco de ganga)')),
        const SizedBox(height: 12),
        // Lista de categorias
        DropdownButtonFormField<int>(
          value: _cats.any((c) => c['id'] == _cat) ? _cat : null,
          decoration: const InputDecoration(labelText: 'Categoria'),
          items: [for (final c in _cats) DropdownMenuItem(value: c['id'] as int, child: Text(c['nome'] as String))],
          onChanged: (v) => setState(() => _cat = v),
        ),
        const SizedBox(height: 12),
        // Lista de tamanhos
        DropdownButtonFormField<String>(
          value: _tamanho,
          decoration: const InputDecoration(labelText: 'Tamanho'),
          items: [for (final t in {...tamanhos, if (_tamanho != null) _tamanho!}) DropdownMenuItem(value: t, child: Text(t))],
          onChanged: (v) => setState(() => _tamanho = v),
        ),
        const SizedBox(height: 12),
        // Lista de estados de conservação
        DropdownButtonFormField<String>(
          value: _conservacao,
          decoration: const InputDecoration(labelText: 'Estado de conservação'),
          items: [for (final t in {...conservacoes, if (_conservacao != null) _conservacao!}) DropdownMenuItem(value: t, child: Text(t))],
          onChanged: (v) => setState(() => _conservacao = v),
        ),
        const SizedBox(height: 12),
        // Campo da descrição
        TextField(controller: _descricao, minLines: 4, maxLines: 6, textAlignVertical: TextAlignVertical.top, decoration: const InputDecoration(labelText: 'Descrição (opcional)', alignLabelWithHint: true)),
        const SizedBox(height: 20),
        // Botão de guardar (fica desativado enquanto guarda)
        FilledButton(
          onPressed: _a ? null : _guardar,
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_a ? 'A guardar...' : (_edita ? 'Guardar alterações' : 'Guardar no armário'))),
        ),
      ]),
    );
  }
}
