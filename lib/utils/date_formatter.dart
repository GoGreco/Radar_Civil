const _meses = [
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

String formatarData(String bruto, {String vazio = 'Sem data'}) {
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
  return '$dia de ${_meses[mes - 1]} de $ano';
}