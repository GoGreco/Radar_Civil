import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'saved_screen.dart';

const _kGreen = Color(0xFF4F8F63);
const _kLaranja = Color(0xFFFFA725);
const _kLink = Color(0xFF1A6FB5);

// Cores da faixa de situação (iguais às de lib/models/situacao.dart).
const _kCorAndamento = Color(0xFFFFA725);
const _kCorAvancado = Color(0xFF15328A);
const _kCorLei = Color(0xFF237227);
const _kCorRejeitado = Color(0xFF722327);
const _kCorEncerrado = Color(0xFFA4A4A4);

const _kUrlCamara = 'https://dadosabertos.camara.leg.br';
const _kUrlSenado = 'https://legis.senado.leg.br/dadosabertos';

/// Em telas largas o conteúdo fica centralizado, igual ao feed da home.
const _kLarguraMaxima = 640.0;

/// Abre um link no navegador (mesmo padrão usado na tela de detalhes).
Future<void> _abrirLink(String url) async {
  final uri = Uri.parse(url);

  if (Platform.isLinux) {
    await Process.run('xdg-open', [url]);
  } else if (Platform.isMacOS) {
    await Process.run('open', [url]);
  } else if (Platform.isWindows) {
    await Process.run('explorer', [url]);
  } else {
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      debugPrint('Não foi possível abrir a URL: $url');
    }
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final compacto = MediaQuery.sizeOf(context).width < 360;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: _kGreen,
        foregroundColor: Colors.white,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.bookmark),
            tooltip: 'Salvos',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SavedScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
        title: const Text(
          'RADAR CIVIL',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _kLarguraMaxima),
              child: Padding(
                padding: EdgeInsets.all(compacto ? 16 : 20),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    
                    SizedBox(height: 16),
                    _Paragrafo(
                      'O Radar Civil é uma plataforma desenvolvida para '
                      'facilitar o acompanhamento das proposições da Câmara '
                      'dos Deputados e do Senado Federal, promovendo '
                      'transparência e acesso à informação para todos os '
                      'cidadãos.',
                    ),
                    _Paragrafo(
                      'Projeto acadêmico desenvolvido para incentivar a '
                      'participação cidadã e a fiscalização das atividades '
                      'legislativas.',
                    ),

                    _Titulo('Não inventamos nada'),
                    _Paragrafo(
                      'Todo o conteúdo exibido aqui vem de fontes oficiais. '
                      'O Radar Civil não cria, não altera e não interpreta '
                      'nenhuma informação: apenas organiza, em um formato '
                      'parecido com um feed de notícias, o que já é público.',
                    ),
                    _Paragrafo(
                      'Também não opinamos sobre os projetos, não indicamos '
                      'em quem votar e não fazemos juízo de valor sobre '
                      'parlamentares ou partidos. A conclusão é sempre sua.',
                    ),

                    _Titulo('De onde vêm os dados'),
                    _Paragrafo(
                      'As informações são consultadas diretamente nas APIs de '
                      'Dados Abertos da Câmara dos Deputados (',
                      trechos: [
                        _Trecho('dadosabertos.camara.leg.br', url: _kUrlCamara),
                        _Trecho(') e do Senado Federal ('),
                        _Trecho(
                          'legis.senado.leg.br/dadosabertos',
                          url: _kUrlSenado,
                        ),
                        _Trecho(
                          '). Se o órgão '
                          'atualizar ou corrigir um dado, o Radar Civil passa a '
                          'mostrar a versão nova na próxima vez que ele for '
                          'carregado.',
                        ),
                      ],
                    ),

                    _Titulo('Como o app funciona'),
                    _Paragrafo(
                      'A tela inicial é um feed de proposições, com abas para '
                      'a Câmara dos Deputados e para o Senado Federal. Cada '
                      'card mostra o tipo, o número e o ano do projeto, '
                      'um resumo, os autores, a data de '
                      'apresentação e uma faixa colorida que indica a '
                      'situação em que ele se encontra.',
                    ),
                    _Paragrafo(
                      'Ao tocar em "Ler mais", você abre a página do projeto, '
                      'com todos os autores em um carrossel, a situação atual, '
                      'o texto do projeto e o botão "Ver Original", que leva '
                      'ao documento oficial. Você também pode filtrar os '
                      'projetos (por tipo, ano, número, deputado, partido, '
                      'tema e situação) e salvar os que quiser acompanhar. Os '
                      'projetos salvos ficam guardados no seu próprio '
                      'aparelho.',
                    ),

                    _Titulo('Sobre a formatação do texto'),
                    _Destaque(
                      'O texto do projeto é extraído automaticamente do PDF '
                      'oficial publicado pela Câmara. '
                      'Por isso, a formatação pode ficar diferente da do '
                      'documento original: quebras de linha, espaçamentos, '
                      'recuos, cabeçalhos e partes em colunas podem aparecer '
                      'fora do lugar ou com palavras separadas de forma '
                      'estranha. Tabelas, imagens e símbolos também podem '
                      'não aparecer.',
                    ),
                    _Paragrafo(
                      'Isso acontece porque um PDF guarda o texto como peças '
                      'posicionadas na página, e não como parágrafos. '
                      'Fazemos o melhor possível para reconstruir a leitura, '
                      'mas o resultado nem sempre é perfeito. Em alguns '
                      'casos o texto também pode não estar disponível ou '
                      'demorar para carregar.',
                    ),
                    _Paragrafo(
                      'Para ler o documento exatamente como foi publicado, '
                      'use sempre o botão "Ver Original".',
                    ),

                    _Titulo('Situação e cores'),
                    _Paragrafo(
                      'A faixa colorida no final de cada card é apenas um '
                      'resumo visual da situação do projeto na Câmara. O '
                      'texto exato da situação, como informado pela Câmara, '
                      'aparece na página do projeto. As cores significam:',
                    ),
                    _LegendaCor(
                      cor: _kCorAndamento,
                      titulo: 'Amarelo: em tramitação',
                      texto: 'O projeto segue pelas etapas normais na '
                          'Câmara, como aguardar parecer, deliberação, '
                          'distribuição ou pauta. ',
                    ),
                    _LegendaCor(
                      cor: _kCorAvancado,
                      titulo: 'Azul: saiu da Câmara',
                      texto: 'O projeto foi enviado ao Senado Federal ou ao '
                          'Congresso Nacional, ou está nos passos finais: '
                          'publicação, envio ao Executivo ou sanção. Isso '
                          'não quer dizer que foi aprovado, pois o Senado pode '
                          'alterar, parar ou rejeitar o projeto, e o '
                          'presidente ainda pode vetá-lo.',
                    ),
                    _LegendaCor(
                      cor: _kCorLei,
                      titulo: 'Verde: virou norma jurídica',
                      texto: 'O projeto foi transformado em norma jurídica, '
                          'como uma lei.',
                    ),
                    _LegendaCor(
                      cor: _kCorRejeitado,
                      titulo: 'Vermelho: vetado ou recusado',
                      texto: 'O projeto foi recusado ou vetado totalmente '
                          'pelo presidente. ',
                    ),
                    _LegendaCor(
                      cor: _kCorEncerrado,
                      titulo: 'Cinza: encerrado ou sem classificação',
                      texto: 'O projeto foi arquivado, retirado ou devolvido '
                          'ao autor, teve a tramitação suspensa ou '
                          'finalizada, ou a situação dele não tem uma cor '
                          'definida no app. ',
                    ),
                    _Destaque(
                      'Atenção: as cores são uma simplificação feita pelo '
                      'Radar Civil para facilitar a leitura e não substituem '
                      'a informação oficial. Uma mesma cor reúne situações '
                      'bem diferentes, e a situação mostrada pode não '
                      'refletir o que acontece depois, por exemplo no '
                      'Senado. Antes de tirar conclusões sobre um projeto, '
                      'leia a situação completa na página dele, confira a '
                      'tramitação no site oficial da Câmara ou do Senado e '
                      'pesquise outras fontes.',
                    ),

                    _Titulo('Limitações'),
                    _Paragrafo(
                      'O Radar Civil depende da disponibilidade e da rapidez '
                      'das APIs oficiais. Se alguma informação demorar a '
                      'aparecer, não carregar ou estiver incompleta, tente '
                      'novamente mais tarde ou consulte o site oficial do '
                      'órgão.',
                    ),

                    SizedBox(height: 12),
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

class _Titulo extends StatelessWidget {
  final String texto;

  const _Titulo(this.texto);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 10),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: _kGreen,
        ),
      ),
    );
  }
}

/// Pedaço de texto de um parágrafo; com [url], vira um link clicável.
class _Trecho {
  final String texto;
  final String? url;

  const _Trecho(this.texto, {this.url});
}

/// Parágrafo simples ou, com [trechos], com links clicáveis no meio do texto.
class _Paragrafo extends StatefulWidget {
  final String texto;
  final List<_Trecho> trechos;

  const _Paragrafo(this.texto, {this.trechos = const []});

  @override
  State<_Paragrafo> createState() => _ParagrafoState();
}

class _ParagrafoState extends State<_Paragrafo> {
  late final List<TapGestureRecognizer?> _recognizers;

  @override
  void initState() {
    super.initState();
    _recognizers = [
      for (final trecho in widget.trechos)
        if (trecho.url == null)
          null
        else
          TapGestureRecognizer()..onTap = () => _abrirLink(trecho.url!),
    ];
  }

  @override
  void dispose() {
    for (final r in _recognizers) {
      r?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text.rich(
        TextSpan(
          style: DefaultTextStyle.of(context).style.copyWith(
                fontSize: 16,
                height: 1.5,
              ),
          children: [
            TextSpan(text: widget.texto),
            for (var i = 0; i < widget.trechos.length; i++)
              TextSpan(
                text: widget.trechos[i].texto,
                recognizer: _recognizers[i],
                style: widget.trechos[i].url == null
                    ? null
                    : const TextStyle(
                        color: _kLink,
                        decoration: TextDecoration.underline,
                        decorationColor: _kLink,
                        fontWeight: FontWeight.w600,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Linha da legenda: faixa colorida (como no card) + título e descrição.
class _LegendaCor extends StatelessWidget {
  final Color cor;
  final String titulo;
  final String texto;

  const _LegendaCor({
    required this.cor,
    required this.titulo,
    required this.texto,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 6,
              decoration: BoxDecoration(
                color: cor,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    texto,
                    style: const TextStyle(fontSize: 15, height: 1.45),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Caixa de destaque, com a barra laranja usada nos botões do app.
class _Destaque extends StatelessWidget {
  final String texto;

  const _Destaque(this.texto);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: const Border(left: BorderSide(color: _kLaranja, width: 4)),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 15,
          height: 1.5,
        ),
      ),
    );
  }
}