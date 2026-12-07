import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

// Cores da app (as mesmas do Figma)
const kPrimary = Color(0xFF8A3FCB); // primary/500
const kBackground = Color(0xFFFFFFFF); // neutral/white
const kAccent = Color(0xFFF4ECFB); // primary/100
const kDanger = Color(0xFFC62F3A); // danger/500

// Nomes bonitos para os estados das peças
const estadosPeca = {
  'no_armario': 'No armário',
  'disponivel': 'Disponível para doar',
  'reservada': 'Reservada',
  'doada': 'Doada',
};

// Nomes bonitos para os estados dos pedidos
const estadosPedido = {
  'pendente': 'Pendente',
  'aceite': 'Aceite',
  'recusado': 'Recusado',
  'concluido': 'Concluído',
};

// Mostra uma mensagem curta em baixo no ecrã
void mostrarMensagem(BuildContext context, String texto) {
  // Esconde a mensagem anterior e mostra a nova
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));
}

/// Executa uma ação da API e mostra o erro numa mensagem. Devolve true se correu bem.
Future<bool> tentar(BuildContext context, Future<void> Function() acao) async {
  // Tenta fazer a ação
  try {
    await acao();
    // Se correu bem, devolve verdadeiro
    return true;
  // Se a API deu erro, mostra a mensagem dela
  } on ApiException catch (e) {
    if (context.mounted) mostrarMensagem(context, e.message);
  // Se foi outro erro, mostra esse erro
  } catch (e) {
    if (context.mounted) mostrarMensagem(context, '$e');
  }
  // Se falhou, devolve falso
  return false;
}

// Caixa de confirmação (Cancelar / Confirmar)
Future<bool> confirmar(BuildContext context, {required String titulo, required String texto, required String botao, bool perigo = false}) async {
  // Abre a caixa e espera pela resposta
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: Text(texto),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        // Botão de confirmar (vermelho se for algo perigoso)
        FilledButton(
          style: perigo ? FilledButton.styleFrom(backgroundColor: kDanger) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(botao),
        ),
      ],
    ),
  );
  // Se fechou sem escolher, conta como "não"
  return r ?? false;
}

// Mostra a foto de uma peça (ou um ícone se não tiver foto)
class FotoPeca extends StatelessWidget {
  // Nome do ficheiro da foto
  final String? foto;
  // Altura da foto
  final double? height;
  final Object? heroTag; // mesma tag na lista e no detalhe => a foto "voa" entre ecrãs
  const FotoPeca(this.foto, {super.key, this.height, this.heroTag});

  @override
  Widget build(BuildContext context) {
    // Endereço completo da foto
    final url = Api.fotoUrl(foto);
    // Imagem de substituição quando não há foto
    final placeholder = Container(
      height: height,
      color: kAccent,
      alignment: Alignment.center,
      child: const Icon(Icons.checkroom, size: 40, color: Colors.black45),
    );
    // Se não há foto mostra o substituto, senão carrega da internet
    final Widget imagem = url == null
        ? placeholder
        : Image.network(url, height: height, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => placeholder);
    // Se tiver heroTag, a foto anima entre ecrãs (Hero)
    return heroTag == null ? imagem : Hero(tag: heroTag!, child: imagem);
  }
}

/// Animação de entrada: o conteúdo aparece com fade e sobe ligeiramente.
/// O [indice] faz os itens de uma lista entrarem um a seguir ao outro.
// Widget que faz o conteúdo aparecer com animação
class Aparecer extends StatelessWidget {
  final int indice;
  final Widget child;
  const Aparecer({super.key, required this.indice, required this.child});

  @override
  Widget build(BuildContext context) {
    // Atraso maior para os itens mais abaixo da lista (máximo 8)
    final atraso = (indice > 8 ? 8 : indice) * 60;
    // Anima um valor de 0 a 1
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      // Duração da animação
      duration: Duration(milliseconds: 350 + atraso),
      // Começa depressa e acaba devagar
      curve: Curves.easeOut,
      // A cada instante muda a transparência e a posição
      builder: (context, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: c),
      ),
      child: child,
    );
  }
}

/// Número que sobe de 0 até ao valor final.
// Widget que mostra um número a subir até ao valor final
class ContadorAnimado extends StatelessWidget {
  final num valor;
  final TextStyle? estilo;
  const ContadorAnimado(this.valor, {super.key, this.estilo});

  @override
  Widget build(BuildContext context) {
    // Anima de 0 até ao valor
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: valor.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      // Mostra o número arredondado
      builder: (context, v, _) => Text('${v.round()}', style: estilo),
    );
  }
}

// Etiqueta pequena com o estado (ex.: "Pendente")
class EstadoChip extends StatelessWidget {
  final String texto;
  const EstadoChip(this.texto, {super.key});
  @override
  // Anima a troca quando o texto muda
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        // Caixinha com cor de fundo e cantos redondos
        child: Container(
          key: ValueKey(texto),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: kAccent, borderRadius: BorderRadius.circular(12)),
          child: Text(texto, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      );
}

/// Carrega dados da API e mostra "a carregar", erro com "tentar de novo" ou o conteúdo.
// Widget que carrega dados da API e trata de a carregar, erro e sucesso
class CarregarLista<T> extends StatefulWidget {
  // Função que vai buscar os dados
  final Future<T> Function() carregar;
  // Função que desenha o ecrã quando os dados chegam
  final Widget Function(BuildContext, T, Future<void> Function()) construir;
  const CarregarLista({super.key, required this.carregar, required this.construir});
  @override
  State<CarregarLista<T>> createState() => _CarregarListaState<T>();
}

// Estado do widget
class _CarregarListaState<T> extends State<CarregarLista<T>> {
  // Dados carregados
  T? _dados;
  // Mensagem de erro, se houver
  String? _erro;
  // Verdadeiro enquanto está a carregar
  bool _a = true;

  // Corre quando o widget é criado
  @override
  void initState() {
    super.initState();
    // Vai buscar os dados
    _ler();
  }

  // Vai buscar os dados à API
  Future<void> _ler() async {
    // Mostra o círculo de carregamento
    setState(() {
      _a = true;
      _erro = null;
    });
    // Tenta carregar
    try {
      final d = await widget.carregar();
      if (mounted) setState(() => _dados = d);
    // Erro da API: guarda a mensagem
    } on ApiException catch (e) {
      if (mounted) setState(() => _erro = e.message);
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    // No fim, deixa de estar a carregar
    } finally {
      if (mounted) setState(() => _a = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Enquanto carrega pela primeira vez, mostra o círculo
    if (_a && _dados == null) return const Center(child: CircularProgressIndicator());
    // Se deu erro, mostra a mensagem e o botão "Tentar de novo"
    if (_erro != null && _dados == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_erro!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _ler, child: const Text('Tentar de novo')),
          ]),
        ),
      );
    }
    // Se está tudo bem, desenha o conteúdo
    return widget.construir(context, _dados as T, _ler);
  }
}


/// Pede uma linha de texto (nome de categoria, motivo de bloqueio, ...). Devolve null se cancelar.
// Abre uma caixa com um campo de texto
Future<String?> pedirTexto(BuildContext context, {required String titulo, required String etiqueta, String inicial = '', String botao = 'Guardar'}) {
  return showDialog<String>(context: context, builder: (c) => _TextoDialog(titulo: titulo, etiqueta: etiqueta, inicial: inicial, botao: botao));
}

// Diálogo com campo de texto
class _TextoDialog extends StatefulWidget {
  final String titulo, etiqueta, inicial, botao;
  const _TextoDialog({required this.titulo, required this.etiqueta, required this.inicial, required this.botao});
  @override
  State<_TextoDialog> createState() => _TextoDialogState();
}

// Estado do diálogo
class _TextoDialogState extends State<_TextoDialog> {
  // Controla o texto escrito (começa com o valor inicial)
  late final TextEditingController _c = TextEditingController(text: widget.inicial);

  @override
  // Liberta o controlador ao fechar
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titulo),
      // Campo de texto com o cursor já ativo
      content: TextField(controller: _c, autofocus: true, decoration: InputDecoration(labelText: widget.etiqueta)),
      actions: [
        // Fecha sem guardar
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        // Fecha e devolve o texto escrito
        FilledButton(onPressed: () => Navigator.pop(context, _c.text.trim()), child: Text(widget.botao)),
      ],
    );
  }
}


/// Pedido de permissão da câmara (como no Figma: só pede, sem avisos).
/// Pergunta uma vez; depois de "Permitir" o sistema mostra o seu próprio pedido.
Future<bool> pedirPermissaoCamara(BuildContext context) async {
  final p = await SharedPreferences.getInstance();
  // Já permitiu antes: segue em frente
  if (p.getBool('camera_ok') ?? false) return true;
  if (!context.mounted) return false;
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Permitir acesso à câmara?'),
      content: const Text('O Armário Consciente precisa da câmara para fotografares a tua peça.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Não permitir')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Permitir')),
      ],
    ),
  );
  if (r == true) await p.setBool('camera_ok', true);
  return r ?? false;
}
