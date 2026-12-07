import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:radar_civil/services/camara_service.dart';
import 'package:radar_civil/services/local_cache.dart';

void main() {
  test('reutiliza proposições do cache para a mesma consulta', () async {
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      return http.Response(
        jsonEncode({
          'dados': [
            {'id': 10, 'siglaTipo': 'PL', 'numero': 1, 'ano': 2026},
          ],
        }),
        200,
      );
    });
    final service = CamaraService(client: client, cache: MemoryCache());

    final first = await service.getProposicoes(tipo: 'PL');
    final second = await service.getProposicoes(tipo: 'PL');

    expect(first, hasLength(1));
    expect(second.single['id'], 10);
    expect(requests, 1);
  });

  test('separa o cache quando os filtros mudam', () async {
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      return http.Response(jsonEncode({'dados': []}), 200);
    });
    final service = CamaraService(client: client, cache: MemoryCache());

    await service.getProposicoes(tipo: 'PL');
    await service.getProposicoes(tipo: 'PEC');

    expect(requests, 2);
  });

  test(
    'filtra situações pelos detalhes e separa o cache por situação',
    () async {
      var requestsDeLista = 0;
      var requestsDeDetalhe = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/api/v2/proposicoes') {
          requestsDeLista++;
          expect(
            request.url.queryParameters.containsKey('codSituacao'),
            isFalse,
          );
          return http.Response(
            jsonEncode({
              'dados': [
                {'id': 10, 'siglaTipo': 'PL'},
                {'id': 20, 'siglaTipo': 'PL'},
              ],
            }),
            200,
          );
        }

        requestsDeDetalhe++;
        final id = int.parse(request.url.pathSegments.last);
        return http.Response(
          jsonEncode({
            'dados': {
              'statusProposicao': {'codSituacao': id == 10 ? '903' : '915'},
            },
          }),
          200,
        );
      });
      final service = CamaraService(client: client, cache: MemoryCache());

      final aguardandoDeliberacao = await service.getProposicoesPagina(
        tipo: 'PL',
        codSituacao: '903',
        itens: 2,
      );
      final aguardandoParecer = await service.getProposicoesPagina(
        tipo: 'PL',
        codSituacao: '915',
        itens: 2,
      );
      final repetida = await service.getProposicoesPagina(
        tipo: 'PL',
        codSituacao: '903',
        itens: 2,
      );

      expect(aguardandoDeliberacao.dados.map((item) => item['id']), [10]);
      expect(aguardandoParecer.dados.map((item) => item['id']), [20]);
      expect(repetida.dados.map((item) => item['id']), [10]);
      expect(aguardandoDeliberacao.temMais, isTrue);
      expect(aguardandoParecer.temMais, isTrue);
      expect(repetida.temMais, isTrue);
      expect(requestsDeLista, 2);
      expect(requestsDeDetalhe, 4);
    },
  );

  test('não reutiliza cache legado sem validar a situação 1090', () async {
    final cache = MemoryCache();
    await cache.write(
      'proposicoes:itens=2&ordem=DESC&ordenarPor=id&pagina=1&siglaTipo=PL&codSituacao=1090',
      jsonEncode({
        'savedAt': DateTime.now().toIso8601String(),
        'data': {
          'dados': [
            {'id': 10, 'siglaTipo': 'PL'},
            {'id': 20, 'siglaTipo': 'PL'},
          ],
          'temMais': true,
        },
      }),
    );

    var requestsDeLista = 0;
    var requestsDeDetalhe = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/v2/proposicoes') {
        requestsDeLista++;
        return http.Response(
          jsonEncode({
            'dados': [
              {'id': 10, 'siglaTipo': 'PL'},
              {'id': 20, 'siglaTipo': 'PL'},
            ],
          }),
          200,
        );
      }

      requestsDeDetalhe++;
      final id = int.parse(request.url.pathSegments.last);
      return http.Response(
        jsonEncode({
          'dados': {
            'statusProposicao': {'codSituacao': id == 10 ? 1090 : 915},
          },
        }),
        200,
      );
    });
    final service = CamaraService(client: client, cache: cache);

    final resultado = await service.getProposicoesPagina(
      tipo: 'PL',
      codSituacao: '1090',
      itens: 2,
    );

    expect(resultado.dados.map((item) => item['id']), [10]);
    expect(requestsDeLista, 1);
    expect(requestsDeDetalhe, 2);
  });

  test('retorna cache expirado quando a rede falha', () async {
    final cache = MemoryCache();
    final client = MockClient((_) async {
      return http.Response('indisponível', 503);
    });
    final service = CamaraService(client: client, cache: cache);

    await cache.write(
      'proposicoes:itens=20&ordem=DESC&ordenarPor=id&pagina=1&siglaTipo=PEC,PLP,PL,MPV,PLV,PDL,PRC,REQ,RIC,RCP,MSC,INC',
      jsonEncode({
        'savedAt': DateTime(2020).toIso8601String(),
        'data': [
          {'id': 42},
        ],
      }),
    );

    final result = await service.getProposicoes();

    expect(result.single['id'], 42);
  });
}
