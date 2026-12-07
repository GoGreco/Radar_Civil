import 'package:flutter_test/flutter_test.dart';
import 'package:radar_civil/utils/date_formatter.dart';

void main() {
  group('formatarData', () {
    test('formata data ISO sem hora', () {
      expect(formatarData('2020-03-10'), '10 de março de 2020');
    });

    test('ignora hora em data ISO', () {
      expect(formatarData('2020-03-10T14:30'), '10 de março de 2020');
    });

    test('formata data no padrão brasileiro', () {
      expect(formatarData('10/03/2020'), '10 de março de 2020');
    });

    test('usa o texto configurado para data vazia', () {
      expect(formatarData('  '), 'Sem data');
      expect(formatarData('', vazio: 'Data indisponível'), 'Data indisponível');
    });

    test('preserva texto de formato não reconhecido', () {
      expect(formatarData('data não informada'), 'data não informada');
    });
  });
}