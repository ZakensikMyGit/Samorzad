import 'package:flutter_test/flutter_test.dart';

import 'package:jawny_samorzad/core/utils/formatters.dart';

void main() {
  test('comparePolish sortuje według polskiego alfabetu', () {
    final names = ['Żak', 'Przykładowy', 'Łukasik', 'Próbna', 'Lis', 'Zając', 'Śliwa', 'Sowa', 'ćwik', 'Cebula'];
    names.sort(comparePolish);
    expect(names, ['Cebula', 'ćwik', 'Lis', 'Łukasik', 'Próbna', 'Przykładowy', 'Sowa', 'Śliwa', 'Zając', 'Żak']);
  });

  test('krótszy prefiks pierwszy, wielkość liter bez znaczenia', () {
    expect(comparePolish('Nowak', 'Nowakowska'), lessThan(0));
    expect(comparePolish('nowak', 'Nowak'), 0);
  });

  test('foldForSearch: małe litery, bez polskich znaków', () {
    expect(foldForSearch('Budżet ŁÓDŹ, Świnoujście'), 'budzet lodz, swinoujscie');
  });
}
