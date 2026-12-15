import 'dart:convert';
import 'dart:io';

import 'package:domain/domain.dart';
import 'package:test/test.dart';

void main() {
  test('allows exactly the transitions listed in transitions.json', () {
    final cases = (jsonDecode(File('test/transitions.json').readAsStringSync()) as List<Object?>)
        .cast<Map<String, Object?>>();
    final expected = {
      for (final c in cases) '${c['action']} ${c['actor']} ${c['from']} ${c['tow']} ${c['to']}',
    };
    final actual = {
      for (final action in JobAction.values)
        for (final actor in JobActor.values)
          for (final from in JobStatus.values)
            for (final tow in [true, false])
              if (nextStatus(action, from, actor: actor, isTow: tow) case final to?)
                '${action.name} ${actor.name} ${from.wireName} $tow ${to.wireName}',
    };
    expect(actual, expected);
  });
}
