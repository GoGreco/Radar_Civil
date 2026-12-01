# Radar Civil

Aplicativo que reúne, em formato de feed, as proposições legislativas da **Câmara dos Deputados** e do **Senado Federal**, para levar mais consciência política ao dia a dia do cidadão.

> Projeto acadêmico do **Centro Universitário de Brasília (CEUB)** – Faculdade de Tecnologia e Ciências Sociais Aplicadas.

## Sobre o projeto

O voto consciente depende de acesso a informações confiáveis sobre o sistema político. O Radar Civil facilita esse acesso ao centralizar dados oficiais sobre a atividade legislativa em uma interface simples, reduzindo a dependência de fontes informais e potencialmente desinformativas.

O app não possui banco de dados próprio: todas as informações vêm em tempo real das APIs de dados abertos do Legislativo.

## Funcionalidades

- **Feed de proposições** em cards, com autor(es), partido, ementa e situação de tramitação, com carregamento paginado ao rolar a tela
- **Alternância entre Câmara dos Deputados e Senado Federal**
- **Filtros** por deputado, partido, número da proposição, ano, tema, situação e tipo de proposição
- **Tela de detalhes** da proposição, com leitura do texto original (extraído do PDF) e acesso ao documento
- **Link para a página oficial** da proposição
- **Proposições salvas**, guardadas localmente no dispositivo
- **Cache local** de catálogos (tipos, anos, temas, situações) para reduzir chamadas à API
- Menu lateral com Home, Filtros e Sobre nós

## Fontes de dados

| Fonte | URL base |
|-------|----------|
| API de Dados Abertos da Câmara dos Deputados | `https://dadosabertos.camara.leg.br/api/v2` |
| Dados Abertos do Senado Federal | `https://legis.senado.leg.br/dadosabertos` |

## Tecnologias

- [Flutter](https://flutter.dev/) / Dart (SDK `^3.11.4`)
- `http` – consumo das APIs REST
- `shared_preferences` – cache local e proposições salvas
- `url_launcher` – abrir links oficiais e documentos
- `syncfusion_flutter_pdf` – extração de texto dos PDFs das proposições
- `google_fonts` – tipografia
- GitHub Actions – CI com `flutter analyze` e `flutter test`

## Como executar

Pré-requisito: [Flutter SDK](https://docs.flutter.dev/get-started/install) instalado.

```bash
git clone https://github.com/GoGreco/Radar_Civil.git
cd Radar_Civil
flutter pub get
flutter run
```

Para rodar os testes:

```bash
flutter test
```

## Estrutura do projeto

```
lib/
├── main.dart            # Ponto de entrada e tema do app
├── models/              # Post, Proposição, Deputados, Situação, Matéria do Senado
├── screens/             # Home (feed), Detalhe, Filtros, Salvos, Sobre
├── services/            # Câmara, Senado, cache local, proposições salvas
└── widgets/             # Cards do feed (Câmara e Senado) e menu lateral
test/                    # Testes de serviço, situação e widget
docs/                    # Documentação negocial/técnica e Resumo Executivo
```

## Documentação

- [Documentação negocial e técnica](docs/documentacao_negocial_tecnica.md)
- [Resumo Executivo](docs/Resumo%20Executivo.pdf)
- [Protótipo no Figma](https://www.figma.com/design/gaD3C9uVO5pUTnsKC0u16Y/Projeto-Consci%C3%AAncia)

## Equipe

| Integrante | Atividades |
|------------|------------|
| Satie Kumeda Chirico | Design |
| Miguel Sant'Ana Menezes | Desenvolvimento |
| Pedro L. R. Greco | Revisão e documentação |

**Orientador:** Prof. Dr. Tiago Leite Pereira
