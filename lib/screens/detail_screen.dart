import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/post.dart';
import '../models/situacao.dart';
import '../services/saved_posts_service.dart';
import 'saved_screen.dart';
import 'package:http/http.dart' as http;
import 'package:syncfusion_flutter_pdf/pdf.dart';
 
// Cores iguais às da tela inicial (home_screen.dart / post_card.dart)
const _kGreen = Color(0xFF4F8F63);
const _kLaranja = Color(0xFFFFA725);
const _kHashtag = Color(0xFF899994);
 
/// Em telas largas (tablet, web, desktop) o conteúdo fica centralizado com
/// esta largura máxima, igual ao feed da home.
const _kLarguraMaxima = 640.0;
 
/// Largura (em dp) abaixo da qual a tela usa medidas mais compactas.
const _kLarguraCompacta = 360.0;
 
const _kFonteTexto = 14.0; // tamanho único do texto do PDF
const _kAlturaLinha = 1.25; // espaçamento entre linhas
 
// ── Data ──────────────────────────────────────────────────────────────────
 
const _kMeses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];
 
/// Converte datas da API (ex.: "2020-03-10T14:30" ou "2020-03-10") em
/// "10 de março de 2020", sem a hora.
///
/// - Data vazia: devolve [vazio].
/// - Formato não reconhecido: devolve o texto original, sem quebrar.
String _formatarData(String bruto, {String vazio = 'Sem data'}) {
  final texto = bruto.trim();
  if (texto.isEmpty) return vazio;
 
  String? ano;
  int? mes;
  int? dia;
 
  final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(texto);
  final br = RegExp(r'^(\d{2})/(\d{2})/(\d{4})').firstMatch(texto);
 
  if (iso != null) {
    ano = iso.group(1);
    mes = int.parse(iso.group(2)!);
    dia = int.parse(iso.group(3)!);
  } else if (br != null) {
    dia = int.parse(br.group(1)!);
    mes = int.parse(br.group(2)!);
    ano = br.group(3);
  }
 
  if (ano == null || mes == null || dia == null || mes < 1 || mes > 12) {
    return texto;
  }
  return '$dia de ${_kMeses[mes - 1]} de $ano';
}
 
// ── Situação (com novas tentativas) ───────────────────────────────────────
 
/// Primeiro usa o cache da home; se a situação não veio (a requisição pode
/// ter falhado ou estourado o tempo quando muitos cards carregam juntos),
/// busca de novo até 3 vezes.
Future<DetalhesProposicao> _buscarSituacao(int proposicaoId) async {
  try {
    final base = await Post.buscarDetalhes(proposicaoId);
    if ((base.descricaoSituacao ?? '').trim().isNotEmpty) return base;
  } catch (_) {}
 
  for (var tentativa = 0; tentativa < 3; tentativa++) {
    try {
      final resp = await http
          .get(Uri.parse(
            'https://dadosabertos.camara.leg.br/api/v2/proposicoes/$proposicaoId',
          ))
          .timeout(const Duration(seconds: 15));
 
      if (resp.statusCode == 200) {
        final dados = jsonDecode(resp.body)['dados'];
        final status = dados['statusProposicao'];
 
        var descricao = (status?['descricaoSituacao'] as String?)?.trim();
        if (descricao == null || descricao.isEmpty) {
          descricao = (status?['descricaoTramitacao'] as String?)?.trim();
        }
 
        if (descricao != null && descricao.isNotEmpty) {
          return DetalhesProposicao(
            urlInteiroTeor: dados['urlInteiroTeor'] as String?,
            descricaoSituacao: descricao,
            codSituacao: status?['codSituacao']?.toString(),
          );
        }
        break; // a API respondeu, mas esse projeto não tem situação
      }
    } catch (_) {}
 
    await Future.delayed(Duration(seconds: 1 + tentativa));
  }
 
  return DetalhesProposicao();
}
 
// ── Autores (todos, não só os 3 principais) ───────────────────────────────
 
class _AutorRef {
  final String nome;
  final String uri;
 
  const _AutorRef(this.nome, this.uri);
 
  /// Id do deputado, quando o autor é um deputado (e não um órgão/comissão).
  String? get deputadoId =>
      RegExp(r'/deputados/(\d+)').firstMatch(uri)?.group(1);
}
 
final Map<int, Future<List<_AutorRef>>> _listaAutoresCache = {};
final Map<String, Future<Autor?>> _deputadoCache = {};
 
Future<List<_AutorRef>> _buscarTodosAutores(int proposicaoId) {
  return _listaAutoresCache.putIfAbsent(
    proposicaoId,
    () => _carregarTodosAutores(proposicaoId),
  );
}
 
Future<List<_AutorRef>> _carregarTodosAutores(int proposicaoId) async {
  try {
    final resp = await http
        .get(Uri.parse(
          'https://dadosabertos.camara.leg.br/api/v2/proposicoes/$proposicaoId/autores',
        ))
        .timeout(const Duration(seconds: 15));
 
    if (resp.statusCode != 200) {
      _listaAutoresCache.remove(proposicaoId);
      return [];
    }
 
    final List lista = (jsonDecode(resp.body)['dados'] as List?) ?? [];
 
    final ordenados = List.of(lista)
      ..sort((a, b) => ((a['ordemAssinatura'] ?? 999) as int)
          .compareTo((b['ordemAssinatura'] ?? 999) as int));
 
    return ordenados
        .map<_AutorRef>((a) => _AutorRef(
              (a['nome'] ?? 'Autor desconhecido').toString(),
              (a['uri'] ?? '').toString(),
            ))
        .toList();
  } catch (_) {
    _listaAutoresCache.remove(proposicaoId);
    return [];
  }
}
 
/// Busca foto e partido do deputado. Só é chamado quando o card do autor
/// aparece na tela (o carrossel é preguiçoso), evitando dezenas de
/// requisições de uma vez quando o projeto tem muitos autores.
Future<Autor?> _buscarDeputado(String deputadoId) {
  return _deputadoCache.putIfAbsent(deputadoId, () async {
    try {
      final resp = await http
          .get(Uri.parse(
            'https://dadosabertos.camara.leg.br/api/v2/deputados/$deputadoId',
          ))
          .timeout(const Duration(seconds: 15));
 
      if (resp.statusCode == 200) {
        final status = jsonDecode(resp.body)['dados']['ultimoStatus'];
        return Autor(
          nome: (status['nome'] ?? '').toString(),
          siglaPartido: (status['siglaPartido'] ?? '').toString(),
          fotoUrl: status['urlFoto']?.toString(),
        );
      }
    } catch (_) {}
    _deputadoCache.remove(deputadoId);
    return null;
  });
}
 
class DetailScreen extends StatefulWidget {
  final Post post;
 
  const DetailScreen(this.post, {super.key});
 
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}
 
class _DetailScreenState extends State<DetailScreen> {
  Post get post => widget.post;
 
  late final Future<List<PdfParagrafo>> _futureTexto = _buscarTextoPdf();
  late final Future<List<_AutorRef>> _futureAutores =
      _buscarTodosAutores(post.id);
  late final Future<DetalhesProposicao> _futureDetalhes =
      _buscarSituacao(post.id);
 
  // ── Botão "ir para o final" ────────────────────────────────────────────
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<bool> _mostrarSetaFim = ValueNotifier(false);
 
  @override
  void dispose() {
    _scroll.dispose();
    _mostrarSetaFim.dispose();
    super.dispose();
  }
 
  /// Mostra a seta enquanto ainda falta rolar bastante até o final.
  void _atualizarSetaFim() {
    final mostrar = _scroll.hasClients && _scroll.position.extentAfter > 200;
    if (mostrar != _mostrarSetaFim.value) _mostrarSetaFim.value = mostrar;
  }
 
  Future<void> _irParaOFim() async {
    if (!_scroll.hasClients) return;
    await _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeInOut,
    );
  }
 
  /// Incrementa ao voltar da tela de salvos, para o botão de salvar reler
  /// se este projeto continua salvo.
  int _versaoSalvos = 0;
 
  Future<void> _abrirSalvos() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SavedScreen()),
    );
    if (!mounted) return;
    setState(() => _versaoSalvos++);
  }
 
  /// Busca o urlInteiroTeor via API e abre no navegador padrão do sistema.
  Future<void> _abrirOriginal() async {
    final pdfUrl = await Post.buscarUrlInteiroTeor(post.id);
 
    if (pdfUrl == null || pdfUrl.isEmpty) {
      debugPrint('urlInteiroTeor não disponível para proposição ${post.id}');
      return;
    }
 
    if (Platform.isLinux) {
      await Process.run('xdg-open', [pdfUrl]);
    } else if (Platform.isMacOS) {
      await Process.run('open', [pdfUrl]);
    } else if (Platform.isWindows) {
      await Process.run('explorer', [pdfUrl]);
    } else {
      if (await canLaunchUrl(Uri.parse(pdfUrl))) {
        await launchUrl(Uri.parse(pdfUrl));
      } else {
        debugPrint('Não foi possível abrir a URL: $pdfUrl');
      }
    }
  }
 
  /// Abre a folha de compartilhamento do sistema com título e link da proposição.
  Future<void> _compartilhar() async {
    final link =
        'https://www.camara.leg.br/proposicoesWeb/fichadetramitacao?idProposicao=${post.id}';
 
    await SharePlus.instance.share(
      ShareParams(
        text: '${post.title}\n$link',
        subject: post.title,
      ),
    );
  }
 
  /// Busca a URL do PDF e extrai o texto com formatação.
  Future<List<PdfParagrafo>> _buscarTextoPdf() async {
    final pdfUrl = await Post.buscarUrlInteiroTeor(post.id);
 
    if (pdfUrl == null || pdfUrl.isEmpty) return [];
 
    final response = await http.get(Uri.parse(pdfUrl));
    if (response.statusCode != 200) {
      throw Exception('Failed to download PDF: ${response.statusCode}');
    }
 
    final document = PdfDocument(inputBytes: response.bodyBytes);
    try {
      return extrairParagrafos(document);
    } finally {
      document.dispose();
    }
  }
 
  @override
  Widget build(BuildContext context) {
    final compacto = MediaQuery.sizeOf(context).width < _kLarguraCompacta;
    final margemLateral = compacto ? 12.0 : 16.0;
    final paddingCard = compacto ? 16.0 : 20.0;
 
    return NotificationListener<Notification>(
      // Reavalia a seta ao rolar e quando o conteúdo muda de tamanho
      // (por exemplo, quando o texto do PDF termina de carregar).
      onNotification: (n) {
        if (n is ScrollNotification || n is ScrollMetricsNotification) {
          _atualizarSetaFim();
        }
        return false;
      },
      child: Scaffold(
        backgroundColor: _kGreen,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: _kGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Voltar',
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'RADAR CIVIL',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.bookmark),
              tooltip: 'Salvos',
              onPressed: _abrirSalvos,
            ),
            const SizedBox(width: 4),
          ],
        ),
        floatingActionButton: ValueListenableBuilder<bool>(
          valueListenable: _mostrarSetaFim,
          builder: (context, mostrar, child) => AnimatedOpacity(
            opacity: mostrar ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: IgnorePointer(ignoring: !mostrar, child: child),
          ),
          child: FloatingActionButton.small(
            heroTag: null,
            backgroundColor: _kLaranja,
            foregroundColor: Colors.black87,
            elevation: 2,
            tooltip: 'Ir para o final',
            onPressed: _irParaOFim,
            child: const Icon(Icons.keyboard_arrow_down, size: 28),
          ),
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            controller: _scroll,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _kLarguraMaxima),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Autores (carrossel com todos) ────────────────────
                    Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 16),
                      child: FutureBuilder<List<_AutorRef>>(
                        future: _futureAutores,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const SizedBox(
                              height: 130,
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                              ),
                            );
                          }
 
                          final autores = snapshot.data ?? const <_AutorRef>[];
 
                          if (autores.isEmpty) {
                            return const _AutorFallback();
                          }
 
                          return _AutoresCarrossel(
                            autores: autores,
                            margemLateral: margemLateral,
                          );
                        },
                      ),
                    ),
 
                    // ── Caixa branca com o conteúdo ──────────────────────
                    Container(
                      margin: EdgeInsets.fromLTRB(
                        margemLateral,
                        0,
                        margemLateral,
                        24,
                      ),
                      padding: EdgeInsets.all(paddingCard),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Situação + ver original + salvar
                          Row(
                            children: [
                              Expanded(
                                child: FutureBuilder<DetalhesProposicao>(
                                  future: _futureDetalhes,
                                  builder: (context, snapshot) {
                                    final detalhes = snapshot.data;
                                    final situacao =
                                        detalhes?.descricaoSituacao;
                                    if (situacao == null || situacao.isEmpty) {
                                      return const SizedBox.shrink();
                                    }
                                    return _SituacaoBadge(
                                      situacao: situacao,
                                      codSituacao: detalhes?.codSituacao,
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              _BotaoIconeCircular(
                                icone: Icons.north_east,
                                tooltip: 'Ver original',
                                onPressed: _abrirOriginal,
                              ),
                              const SizedBox(width: 6),
                              _BotaoIconeCircular(
                                icone: Icons.share,
                                tooltip: 'Compartilhar',
                                onPressed: _compartilhar,
                              ),
                              const SizedBox(width: 6),
                              _SalvarButton(
                                key: ValueKey(
                                    'salvar-${post.id}-$_versaoSalvos'),
                                post: post,
                              ),
                            ],
                          ),
 
                          const SizedBox(height: 18),
 
                          Text(
                            post.title,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1A1A1A),
                            ),
                          ),
 
                          const SizedBox(height: 18),
 
                          // Texto extraído do PDF (formatação mantida)
                          FutureBuilder<List<PdfParagrafo>>(
                            future: _futureTexto,
                            builder: (context, snapshot) {
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 16),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                );
                              }
 
                              if (snapshot.hasError) {
                                return Text(
                                  'Não foi possível carregar o texto original.',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.red.shade700,
                                  ),
                                );
                              }
 
                              final paragrafos = snapshot.data ?? [];
                              if (paragrafos.isEmpty) {
                                return const Text(
                                  'Texto original não disponível.',
                                );
                              }
 
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final p in paragrafos)
                                    Padding(
                                      padding: EdgeInsets.only(
                                        left: p.indent,
                                        top: p.spaceBefore,
                                      ),
                                      child: SizedBox(
                                        width: double.infinity,
                                        child: Text.rich(
                                          TextSpan(children: p.spans),
                                          textAlign: p.align,
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
 
                          const SizedBox(height: 12),
 
                          // Hashtags
                          Wrap(
                            spacing: 8,
                            runSpacing: 2,
                            children: [
                              if (post.tipo.isNotEmpty) _HashtagText(post.tipo),
                              if (post.ano.isNotEmpty) _HashtagText(post.ano),
                            ],
                          ),
 
                          const SizedBox(height: 18),
 
                          // Data + Voltar
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _formatarData(
                                    post.date,
                                    vazio: 'Data não informada',
                                  ),
                                  style: const TextStyle(
                                    fontStyle: FontStyle.italic,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              TextButton(
                                style: TextButton.styleFrom(
                                  backgroundColor: _kHashtag,
                                  foregroundColor: Colors.black87,
                                  minimumSize: const Size(0, 36),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 32,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                onPressed: () => Navigator.pop(context),
                                child: const Text(
                                  'Voltar',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
 
                          const SizedBox(height: 28),
 
                          // Ver Original
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _kLaranja,
                                foregroundColor: Colors.black87,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              onPressed: _abrirOriginal,
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Ver Original',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  SizedBox(width: 6),
                                  Icon(Icons.north_east, size: 16),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
 
// ── Extração de PDF com formatação ────────────────────────────────────────
 
class PdfParagrafo {
  final List<TextSpan> spans;
  final TextAlign align;
  final double indent;
  final double spaceBefore;
 
  PdfParagrafo(this.spans, this.align, this.indent, this.spaceBefore);
}
 
List<PdfParagrafo> extrairParagrafos(PdfDocument document) {
  final extractor = PdfTextExtractor(document);
  final porPagina = <List<TextLine>>[];
  final larguras = <double>[];
  final freq = <double, int>{};
  double minLeft = double.infinity;
 
  for (var i = 0; i < document.pages.count; i++) {
    final linhas =
        extractor.extractTextLines(startPageIndex: i, endPageIndex: i);
    porPagina.add(linhas);
    larguras.add(document.pages[i].size.width);
 
    for (final l in linhas) {
      if (l.text.trim().isEmpty) continue;
      final s = double.parse(l.fontSize.toStringAsFixed(1));
      freq[s] = (freq[s] ?? 0) + l.text.length;
      if (l.bounds.left < minLeft) minLeft = l.bounds.left;
    }
  }
 
  // Tamanho de fonte mais comum = corpo do texto (usado só para detectar
  // mudanças de tamanho entre parágrafos)
  final base = freq.isEmpty
      ? 12.0
      : freq.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
 
  final resultado = <PdfParagrafo>[];
 
  var spans = <TextSpan>[];
  var align = TextAlign.left;
  var indent = 0.0;
  var antes = 0.0;
  double? ultimoBottom;
  double ultimoSize = base;
  double ultimoLeft = minLeft;
 
  void fechar() {
    if (spans.isNotEmpty) {
      resultado.add(PdfParagrafo(spans, align, indent, antes));
    }
    spans = <TextSpan>[];
  }
 
  for (var p = 0; p < porPagina.length; p++) {
    final larguraPagina = larguras[p];
    ultimoBottom = null; // nova página não força novo parágrafo
 
    for (final linha in porPagina[p]) {
      if (linha.text.trim().isEmpty) continue;
 
      final size = linha.fontSize;
      final gap = ultimoBottom == null ? 0.0 : linha.bounds.top - ultimoBottom;
 
      final mudouTamanho = (size - ultimoSize).abs() > 1;
      final espacoGrande = gap > size * 0.5;
      final recuoNovo = linha.bounds.left - ultimoLeft > 10;
 
      if (spans.isNotEmpty && (mudouTamanho || espacoGrande || recuoNovo)) {
        fechar();
      }
 
      if (spans.isEmpty) {
        // Propriedades do parágrafo definidas pela primeira linha
        final centroLinha = linha.bounds.left + linha.bounds.width / 2;
        final centralizado =
            (centroLinha - larguraPagina / 2).abs() < 10 &&
                linha.bounds.left - minLeft > 20;
        align = centralizado ? TextAlign.center : TextAlign.left;
        indent = centralizado
            ? 0
            : ((linha.bounds.left - minLeft) * 0.5).clamp(0.0, 60.0);
        antes = resultado.isEmpty ? 0 : (gap > 0 ? 8 : 4);
      }
 
      for (final palavra in linha.wordCollection) {
        spans.add(TextSpan(
          text: '${palavra.text} ',
          style: _estilo(palavra),
        ));
      }
 
      ultimoBottom = linha.bounds.bottom;
      ultimoSize = size;
      ultimoLeft = linha.bounds.left;
    }
  }
  fechar();
  return resultado;
}
 
TextStyle _estilo(TextWord w) {
  final nome = w.fontName.toLowerCase();
  final negrito =
      w.fontStyle.contains(PdfFontStyle.bold) || nome.contains('bold');
  final italico =
      w.fontStyle.contains(PdfFontStyle.italic) || nome.contains('italic');
  final sublinhado = w.fontStyle.contains(PdfFontStyle.underline);
 
  return GoogleFonts.montserrat(
    fontSize: _kFonteTexto,
    fontWeight: negrito ? FontWeight.bold : FontWeight.normal,
    fontStyle: italico ? FontStyle.italic : FontStyle.normal,
    decoration: sublinhado ? TextDecoration.underline : TextDecoration.none,
    height: _kAlturaLinha,
    color: Colors.grey.shade800,
  );
}
 
// ── Widgets auxiliares ────────────────────────────────────────────────────
 
/// Carrossel horizontal com TODOS os autores do projeto.
/// Funciona com toque, mouse (arrastar) e trackpad.
class _AutoresCarrossel extends StatelessWidget {
  final List<_AutorRef> autores;
  final double margemLateral;
 
  const _AutoresCarrossel({
    required this.autores,
    required this.margemLateral,
  });
 
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Mostra ~3 cards por vez, com limites para telas pequenas/grandes.
        final larguraCard = (constraints.maxWidth / 3.2).clamp(96.0, 132.0);
        final fotoLargura = larguraCard - 16;
        final fotoAltura = fotoLargura * 1.1;
 
        final escala = MediaQuery.textScalerOf(context);
        final alturaTextos = escala.scale(11) * 1.4 + escala.scale(11) * 1.4;
        final alturaCard = 8 + fotoAltura + 6 + alturaTextos + 10;
 
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              height: alturaCard,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.trackpad,
                    PointerDeviceKind.stylus,
                  },
                ),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: margemLateral),
                  itemCount: autores.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, index) => _AutorCard(
                    autor: autores[index],
                    largura: larguraCard,
                    fotoAltura: fotoAltura,
                  ),
                ),
              ),
            ),
            if (autores.length > 1)
              Padding(
                padding:
                    EdgeInsets.fromLTRB(margemLateral, 10, margemLateral, 0),
                child: Text(
                  '${autores.length} autores',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
          ],
        );
      },
    );
  }
}
 
class _AutorCard extends StatelessWidget {
  final _AutorRef autor;
  final double largura;
  final double fotoAltura;
 
  const _AutorCard({
    required this.autor,
    required this.largura,
    required this.fotoAltura,
  });
 
  @override
  Widget build(BuildContext context) {
    final deputadoId = autor.deputadoId;
 
    return FutureBuilder<Autor?>(
      future: deputadoId == null ? null : _buscarDeputado(deputadoId),
      builder: (context, snapshot) {
        final dep = snapshot.data;
        final nome =
            (dep != null && dep.nome.isNotEmpty) ? dep.nome : autor.nome;
        final partido = dep?.siglaPartido ?? '';
        final foto = dep?.fotoUrl;
        final temFoto = foto != null && foto.isNotEmpty;
        final fotoLargura = largura - 16;
 
        return Container(
          width: largura,
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: temFoto
                    ? Image.network(
                        foto,
                        width: fotoLargura,
                        height: fotoAltura,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        errorBuilder: (_, __, ___) => _AutorFotoFallback(
                          largura: fotoLargura,
                          altura: fotoAltura,
                        ),
                      )
                    : _AutorFotoFallback(
                        largura: fotoLargura,
                        altura: fotoAltura,
                      ),
              ),
              const SizedBox(height: 6),
              Text(
                nome.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  height: 1.4,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                partido,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
 
class _AutorFotoFallback extends StatelessWidget {
  final double largura;
  final double altura;
 
  const _AutorFotoFallback({required this.largura, required this.altura});
 
  @override
  Widget build(BuildContext context) {
    return Container(
      width: largura,
      height: altura,
      color: Colors.white24,
      child: const Icon(Icons.person, color: Colors.white70, size: 36),
    );
  }
}
 
class _AutorFallback extends StatelessWidget {
  const _AutorFallback();
 
  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        CircleAvatar(
          radius: 40,
          backgroundColor: Colors.white24,
          child: Icon(Icons.person, size: 40, color: Colors.white70),
        ),
        SizedBox(height: 10),
        Text(
          'Câmara dos Deputados',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
 
/// Situação do projeto: bolinha + texto, na mesma cor da faixa de status
/// dos cards da home (corDaSituacao).
class _SituacaoBadge extends StatelessWidget {
  final String situacao;
  final String? codSituacao;
 
  const _SituacaoBadge({required this.situacao, this.codSituacao});
 
  @override
  Widget build(BuildContext context) {
    final cor = corDaSituacao(codSituacao);
 
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            situacao.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: cor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ],
    );
  }
}
 
class _HashtagText extends StatelessWidget {
  final String label;
 
  const _HashtagText(this.label);
 
  @override
  Widget build(BuildContext context) {
    return Text(
      '#$label',
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 13,
        color: _kHashtag,
      ),
    );
  }
}
 
/// Botão redondo com contorno (ícone de seta no topo do card).
class _BotaoIconeCircular extends StatelessWidget {
  final IconData icone;
  final String tooltip;
  final VoidCallback onPressed;
 
  const _BotaoIconeCircular({
    required this.icone,
    required this.tooltip,
    required this.onPressed,
  });
 
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onPressed,
        radius: 20,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.grey.shade600, width: 1.3),
          ),
          child: Icon(icone, size: 14, color: Colors.grey.shade700),
        ),
      ),
    );
  }
}
 
class _SalvarButton extends StatefulWidget {
  final Post post;
 
  const _SalvarButton({super.key, required this.post});
 
  @override
  State<_SalvarButton> createState() => _SalvarButtonState();
}
 
class _SalvarButtonState extends State<_SalvarButton> {
  final SavedPostsService _service = SavedPostsService();
 
  bool _salvo = false;
  bool _carregado = false;
 
  @override
  void initState() {
    super.initState();
    _carregar();
  }
 
  Future<void> _carregar() async {
    final salvo = await _service.estaSalvo(widget.post.id);
    if (!mounted) return;
    setState(() {
      _salvo = salvo;
      _carregado = true;
    });
  }
 
  Future<void> _alternar() async {
    setState(() => _salvo = !_salvo);
    final estado = await _service.alternar(widget.post);
    if (!mounted) return;
    setState(() => _salvo = estado);
  }
 
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: _salvo ? 'Remover dos salvos' : 'Salvar',
      child: InkResponse(
        onTap: _carregado ? _alternar : null,
        radius: 22,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Icon(
            _salvo ? Icons.bookmark : Icons.bookmark_border,
            size: 30,
            color: _salvo ? _kGreen : Colors.grey.shade600,
          ),
        ),
      ),
    );
  }
}
 