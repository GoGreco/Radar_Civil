import 'package:flutter/material.dart';
import 'about_screen.dart';
import 'home_screen.dart';

const _kGreen = Color(0xFF4F8F63);
const _kGreenEscuro = Color(0xFF237227);
const _kLaranja = Color(0xFFFFA725);

/// Tela inicial do app: o usuário escolhe por qual casa legislativa
/// ("porta") quer entrar antes de ver o feed de proposições.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  void _abrirFeed(BuildContext context, {required bool senado}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HomeScreen(abrirSenado: senado),
      ),
    );
  }

  void _abrirComoFunciona(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AboutScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const _Cabecalho(),
            Expanded(
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: CustomPaint(painter: _OndaPainter()),
                  ),
                  Column(
                    children: [
                      const SizedBox(height: 32),
                      const _Titulo(),
                      const SizedBox(height: 28),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                children: [
                                  _PortaCard(
                                    icone: Icons.balance,
                                    rotulo: 'Senado\nFederal',
                                    onTap: () =>
                                        _abrirFeed(context, senado: true),
                                  ),
                                  const _LinhaPontilhada(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                children: [
                                  _PortaCard(
                                    icone: Icons.history_edu,
                                    rotulo: 'Câmara dos\nDeputados',
                                    onTap: () =>
                                        _abrirFeed(context, senado: false),
                                  ),
                                  const _LinhaPontilhada(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: _BotaoComoFunciona(
                  onTap: () => _abrirComoFunciona(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cabecalho extends StatelessWidget {
  const _Cabecalho();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: _kGreenEscuro,
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chevron_left, color: Colors.white, size: 26),
          SizedBox(width: 2),
          Text(
            'C',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(width: 2),
          Icon(Icons.chevron_right, color: Colors.white, size: 26),
        ],
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        RichText(
          textAlign: TextAlign.center,
          text: const TextSpan(
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w500,
            ),
            children: [
              TextSpan(text: 'ESCOLHA UMA '),
              TextSpan(
                text: 'PORTA',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(width: 72, height: 3, color: _kLaranja),
      ],
    );
  }
}

class _PortaCard extends StatelessWidget {
  final IconData icone;
  final String rotulo;
  final VoidCallback onTap;

  const _PortaCard({
    required this.icone,
    required this.rotulo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 10),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white, width: 1.4),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, color: Colors.white, size: 30),
            const SizedBox(height: 12),
            Text(
              rotulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinhaPontilhada extends StatelessWidget {
  const _LinhaPontilhada();

  static const _pontos = 6;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: List.generate(
          _pontos,
          (_) => const Padding(
            padding: EdgeInsets.symmetric(vertical: 3),
            child: SizedBox(
              width: 3,
              height: 3,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white70,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BotaoComoFunciona extends StatelessWidget {
  final VoidCallback onTap;

  const _BotaoComoFunciona({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: _kLaranja,
          foregroundColor: Colors.black87,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: onTap,
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Como funciona',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            SizedBox(width: 8),
            Icon(Icons.north_east, size: 16),
          ],
        ),
      ),
    );
  }
}

/// Pinta a área verde com dois recortes em formato de cúpula na base,
/// alinhados com os cartões de cada "porta" — como se a luz passasse por
/// baixo delas até o chão branco.
class _OndaPainter extends CustomPainter {
  const _OndaPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _kGreen;

    const alturaCupula = 46.0;
    final larguraCupula = size.width * 0.3;
    final centroEsquerdo = size.width * 0.27;
    final centroDireito = size.width * 0.73;
    final base = size.height;

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, base)
      ..lineTo(centroDireito + larguraCupula / 2, base)
      ..quadraticBezierTo(
        centroDireito,
        base - alturaCupula,
        centroDireito - larguraCupula / 2,
        base,
      )
      ..lineTo(centroEsquerdo + larguraCupula / 2, base)
      ..quadraticBezierTo(
        centroEsquerdo,
        base - alturaCupula,
        centroEsquerdo - larguraCupula / 2,
        base,
      )
      ..lineTo(0, base)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _OndaPainter oldDelegate) => false;
}
