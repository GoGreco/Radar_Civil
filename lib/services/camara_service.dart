import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'local_cache.dart';

class ProposicoesPagina {
  final List<dynamic> dados;
  final bool temMais;

  const ProposicoesPagina({required this.dados, required this.temMais});
}

class CamaraService {
  static const String baseUrl =
      "https://dadosabertos.camara.leg.br/api/v2";

  CamaraService({http.Client? client, LocalCache? cache})
      : _client = client ?? http.Client(),
        _cache = cache;

  final http.Client _client;
  LocalCache? _cache;

  static const _proposicoesTtl = Duration(minutes: 5);
  static const _catalogoTtl = Duration(hours: 24);

  static const List<String> tiposPermitidos = [
  'PEC', // Proposta de Emenda à Constituição
  'PLP', // Projeto de Lei Complementar
  'PL',  // Projeto de Lei
  'MPV', // Medida Provisória
  'PLV', // Projeto de Lei de Conversão
  'PDL', // Projeto de Decreto Legislativo
  'PRC', // Projeto de Resolução
  'REQ', // Requerimento
  'RIC', // Requerimento de Informação
  'RCP', // Requerimento de Instituição de CPI
  'MSC', // Mensagem
  'INC', // Indicação
  ];

  Future<LocalCache> get _localCache async {
    if (_cache != null) {
      return _cache!;
    }

    final preferences = await SharedPreferences.getInstance();
    return _cache = SharedPreferencesCache(preferences);
  }

  Future<List<dynamic>> getProposicoes({
    String? tipo,
    String? ano,
    String? numero,
    String? deputado,
    String? partido,
    String? codTema,
    String? codSituacao,
    int pagina = 1,
    int itens = 20,
  }) async => (await getProposicoesPagina(
    tipo: tipo,
    ano: ano,
    numero: numero,
    deputado: deputado,
    partido: partido,
    codTema: codTema,
    codSituacao: codSituacao,
    pagina: pagina,
    itens: itens,
  )).dados;

  Future<ProposicoesPagina> getProposicoesPagina({
    String? tipo,
    String? ano,
    String? numero,
    String? deputado,
    String? partido,
    String? codTema,
    String? codSituacao,
    int pagina = 1,
    int itens = 20,
  }) async {
    final normalizedPage = pagina < 1 ? 1 : pagina;
    final normalizedItems = itens.clamp(1, 100);
    final query = <String, String>{
      'ordem': 'DESC',
      'ordenarPor': 'id',
      'pagina': '$normalizedPage',
      'itens': '$normalizedItems',
      'siglaTipo': (tipo != null && tiposPermitidos.contains(tipo))
        ? tipo
        : tiposPermitidos.join(','),
      if (ano?.isNotEmpty == true) 'ano': ano!,
      if (numero?.isNotEmpty == true) 'numero': numero!,
      if (deputado?.isNotEmpty == true) 'autor': deputado!,
      if (partido?.isNotEmpty == true) 'siglaPartidoAutor': partido!,
      if (codTema?.isNotEmpty == true) 'codTema': codTema!,
    };
    final filtroSituacao = codSituacao?.isNotEmpty == true
        ? '&codSituacao=${Uri.encodeQueryComponent(codSituacao!)}'
        : '';
    final versaoCacheSituacao = codSituacao?.isNotEmpty == true
      ? 'situacao-v2:'
      : '';
    final cacheKey =
      'proposicoes:$versaoCacheSituacao${_canonicalQuery(query)}$filtroSituacao';
    final cache = await _localCache;
    final cached = await _readFreshProposicoesPagina(
      cache,
      cacheKey,
      _proposicoesTtl,
      normalizedItems,
    );
    if (cached != null) {
      return cached;
    }

    final uri = Uri.parse('$baseUrl/proposicoes').replace(queryParameters: query);

    try {
      final response = await _client
          .get(uri, headers: {'accept': 'application/json'})
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw Exception('Erro ao carregar proposições (${response.statusCode})');
      }

      final decoded = jsonDecode(response.body);
      final dados = decoded['dados'];
      if (dados is! List) {
        throw const FormatException('Resposta de proposições inválida');
      }

      final temMais = dados.length >= normalizedItems;
      var result = List<dynamic>.from(dados);
      if (codSituacao?.isNotEmpty == true) {
        final situacoes = await Future.wait(
          result.map((item) async {
            if (item is! Map || item['id'] == null) return null;
            final id = int.tryParse(item['id'].toString());
            if (id == null) return null;
            return _buscarCodSituacao(id);
          }),
        );
        result = [
          for (var index = 0; index < result.length; index++)
            if (situacoes[index] == codSituacao) result[index],
        ];
      }

      final paginaResultante = ProposicoesPagina(
        dados: result,
        temMais: temMais,
      );
      await _writeJson(cache, cacheKey, {'dados': result, 'temMais': temMais});
      return paginaResultante;
    } catch (error) {
      final stale = await _readCachedProposicoesPagina(
        cache,
        cacheKey,
        normalizedItems,
      );
      if (stale != null) {
        return stale;
      }
      throw Exception('Não foi possível carregar proposições: $error');
    }
  }

  Future<String?> _buscarCodSituacao(int proposicaoId) async {
    final uri = Uri.parse('$baseUrl/proposicoes/$proposicaoId');
    final response = await _client
        .get(uri, headers: {'accept': 'application/json'})
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception(
        'Erro ao carregar situação da proposição (${response.statusCode})',
      );
    }

    final decoded = jsonDecode(response.body);
    final dados = decoded['dados'];
    if (dados is! Map) return null;
    final status = dados['statusProposicao'];
    if (status is! Map) return null;
    return status['codSituacao']?.toString();
  }

  Future<ProposicoesPagina?> _readFreshProposicoesPagina(
    LocalCache cache,
    String key,
    Duration ttl,
    int itens,
  ) async {
    final envelope = await _readCached(cache, key);
    if (!_isFresh(envelope, ttl)) return null;
    return _decodeProposicoesPagina(envelope['data'], itens);
  }

  Future<ProposicoesPagina?> _readCachedProposicoesPagina(
    LocalCache cache,
    String key,
    int itens,
  ) async {
    final envelope = await _readCached(cache, key);
    if (envelope is! Map) return null;
    return _decodeProposicoesPagina(envelope['data'], itens);
  }

  ProposicoesPagina? _decodeProposicoesPagina(dynamic data, int itens) {
    if (data is Map && data['dados'] is List && data['temMais'] is bool) {
      return ProposicoesPagina(
        dados: List<dynamic>.from(data['dados'] as List),
        temMais: data['temMais'] as bool,
      );
    }
    if (data is List) {
      final dados = List<dynamic>.from(data);
      return ProposicoesPagina(dados: dados, temMais: dados.length >= itens);
    }
    return null;
  }

  Future<List<String>> getTiposProposicao() async {
  return _getCachedCatalog('tipos', tiposPermitidos);
}

  Future<List<String>> getAnos() async {
    final anoAtual = DateTime.now().year;
    final fallback = List.generate(
      10,
      (index) => (anoAtual - index).toString(),
    );
    return _getCachedCatalog('anos', fallback);
  }

  Future<List<Map<String, String>>> getTemas() async {
    const fallback = [
      {'cod': '34', 'nome': 'Administração Pública'},
      {'cod': '35', 'nome': 'Arte, Cultura e Religião'},
      {'cod': '37', 'nome': 'Comunicações'},
      {'cod': '39', 'nome': 'Esporte e Lazer'},
      {'cod': '40', 'nome': 'Economia'},
      {'cod': '41', 'nome': 'Cidades e Desenvolvimento Urbano'},
      {'cod': '42', 'nome': 'Direito Civil e Processual Civil'},
      {'cod': '43', 'nome': 'Direito Penal e Processual Penal'},
      {'cod': '44', 'nome': 'Direitos Humanos e Minorias'},
      {'cod': '46', 'nome': 'Educação'},
      {'cod': '48', 'nome': 'Meio Ambiente e Desenvolvimento Sustentável'},
      {'cod': '51', 'nome': 'Estrutura Fundiária'},
      {'cod': '52', 'nome': 'Previdência e Assistência Social'},
      {'cod': '53', 'nome': 'Processo Legislativo e Atuação Parlamentar'},
      {'cod': '54', 'nome': 'Energia, Recursos Hídricos e Minerais'},
      {'cod': '55', 'nome': 'Relações Internacionais e Comércio Exterior'},
      {'cod': '56', 'nome': 'Saúde'},
      {'cod': '57', 'nome': 'Defesa e Segurança'},
      {'cod': '58', 'nome': 'Trabalho e Emprego'},
      {'cod': '60', 'nome': 'Turismo'},
      {'cod': '61', 'nome': 'Viação, Transporte e Mobilidade'},
      {'cod': '62', 'nome': 'Ciência, Tecnologia e Inovação'},
      {'cod': '64', 'nome': 'Agricultura, Pecuária, Pesca e Extrativismo'},
      {'cod': '66', 'nome': 'Indústria, Comércio e Serviços'},
      {'cod': '67', 'nome': 'Direito e Defesa do Consumidor'},
      {'cod': '68', 'nome': 'Direito Constitucional'},
      {'cod': '70', 'nome': 'Finanças Públicas e Orçamento'},
      {'cod': '72', 'nome': 'Homenagens e Datas Comemorativas'},
      {'cod': '74', 'nome': 'Política, Partidos e Eleições'},
      {'cod': '76', 'nome': 'Direito e Justiça'},
      {'cod': '85', 'nome': 'Ciências Exatas e da Terra'},
      {'cod': '86', 'nome': 'Ciências Sociais e Humanas'},
    ];
    final cache = await _localCache;
    final cached = await _readFreshMapList(cache, 'catalogo:temas', _catalogoTtl);
    if (cached != null) {
      return cached;
    }

    await _writeJson(cache, 'catalogo:temas', fallback);
    return fallback;
  }

  Future<List<Map<String, String>>> getSituacoes() async {
    const fallback = [
      {'cod': '903', 'nome': 'Aguardando Deliberação'},
      {'cod': '915', 'nome': 'Aguardando Parecer'},
      {'cod': '906', 'nome': 'Aguardando Distribuição'},
      {'cod': '924', 'nome': 'Pronta para Pauta'},
      {'cod': '925', 'nome': 'Tramitando em Conjunto'},
      {'cod': '923', 'nome': 'Arquivada'},
      {'cod': '950', 'nome': 'Retirado pelo(a) Autor(a)'},
      {'cod': '941', 'nome': 'Recusado'},
      {'cod': '937', 'nome': 'Vetado totalmente'},
    ];

    final cache = await _localCache;
    final cached =
        await _readFreshMapList(cache, 'catalogo:situacoes', _catalogoTtl);
    if (cached != null) {
      return cached;
    }

    try {
      final uri = Uri.parse('$baseUrl/referencias/proposicoes/codSituacao');
      final response = await _client
          .get(uri, headers: {'accept': 'application/json'})
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final dados = decoded['dados'];

        if (dados is List) {
          final situacoes = dados
              .whereType<Map>()
              .map((item) => {
                    'cod': (item['cod'] ?? '').toString(),
                    'nome': (item['nome'] ?? '').toString(),
                  })
              .where((item) =>
                  item['cod']!.isNotEmpty && item['nome']!.isNotEmpty)
              .toList();

          if (situacoes.isNotEmpty) {
            await _writeJson(cache, 'catalogo:situacoes', situacoes);
            return situacoes;
          }
        }
      }
    } catch (_) {
      // Mantém o fallback abaixo quando a API está indisponível.
    }

    await _writeJson(cache, 'catalogo:situacoes', fallback);
    return fallback;
  }

  Future<List<String>> _getCachedCatalog(
    String name,
    List<String> fallback,
  ) async {
    final cache = await _localCache;
    final key = 'catalogo:$name';
    final cached = await _readFreshStringList(cache, key, _catalogoTtl);
    if (cached != null) {
      return cached;
    }

    await _writeJson(cache, key, fallback);
    return fallback;
  }

  String _canonicalQuery(Map<String, String> query) {
    final entries = query.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return entries.map((entry) => '${entry.key}=${entry.value}').join('&');
  }

  Future<void> _writeJson(
    LocalCache cache,
    String key,
    Object value,
  ) async {
    await cache.write(
      key,
      jsonEncode({'savedAt': DateTime.now().toIso8601String(), 'data': value}),
    );
  }

  Future<dynamic> _readCached(LocalCache cache, String key) async {
    final raw = await cache.read(key);
    if (raw == null) {
      return null;
    }

    try {
      return jsonDecode(raw);
    } catch (_) {
      await cache.remove(key);
      return null;
    }
  }

  Future<List<dynamic>?> _readFreshList(
    LocalCache cache,
    String key,
    Duration ttl,
  ) async {
    final envelope = await _readCached(cache, key);
    if (!_isFresh(envelope, ttl)) {
      return null;
    }
    final data = envelope['data'];
    return data is List ? List<dynamic>.from(data) : null;
  }

  Future<List<String>?> _readFreshStringList(
    LocalCache cache,
    String key,
    Duration ttl,
  ) async {
    final data = await _readFreshList(cache, key, ttl);
    return data?.map((value) => value.toString()).toList();
  }

  Future<List<Map<String, String>>?> _readFreshMapList(
    LocalCache cache,
    String key,
    Duration ttl,
  ) async {
    final data = await _readFreshList(cache, key, ttl);
    if (data == null) {
      return null;
    }
    return data
        .whereType<Map>()
        .map((item) => item.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            ))
        .toList();
  }

  bool _isFresh(dynamic envelope, Duration ttl) {
    if (envelope is! Map || envelope['savedAt'] is! String) {
      return false;
    }
    final savedAt = DateTime.tryParse(envelope['savedAt'] as String);
    return savedAt != null && DateTime.now().difference(savedAt) <= ttl;
  }
}
