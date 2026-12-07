import 'package:flutter_test/flutter_test.dart';
import 'package:neuroscan/parts/fyras/voice_commands.dart';

String p(String s) => parseCommands(s).join(' | ');

void main() {
  test('plusieurs valeurs dans une phrase, décimales à la française', () {
    expect(p('Glycémie 100, insuline 9,7, résistine 29 virgule 6 et IMC 31,6'),
        'set Glucose=100.0 | set Insulin=9.7 | set Resistin=29.6 | set BMI=31.6');
    expect(p('le sucre est à 85'), 'set Glucose=85.0');
    expect(p('glycémie'), ''); // pas de nombre : rien
  });

  test('« et si » et « objectif » ne sont que des simulations', () {
    expect(p('et si la glycémie passe à 85'), 'sim Glucose=85.0');
    expect(p('objectif insuline 5'), 'sim Insulin=5.0');
    expect(p('retour aux valeurs réelles'), 'real');
  });

  test('patiente, programme, enregistrement', () {
    expect(p('patiente Amel'), 'patient amel');
    expect(p('patiente FUL-NA9D glycémie 90'), 'patient FUL-NA9D | set Glucose=90.0');
    expect(p('inscris-la au programme puis enregistre'), 'programme true | save');
    expect(p('pas de programme'), 'programme false');
  });

  test('cartes et commandes', () {
    expect(p('montre le suivi'), 'show suivi');
    expect(p('ferme l’aperçu'), 'hide apercu');
    expect(p('affiche et si'), 'show etsi');
    expect(p('pourquoi ?'), 'why');
    expect(p('recommence'), 'reset');
  });

  test('mot d’éveil « Docteur » et visite guidée', () {
    expect(afterWake('Hey Doctor, glycémie 100'), 'glycémie 100');
    expect(afterWake('docteur'), '');
    expect(afterWake('Dis docteur, insuline 9,7'), 'insuline 9,7');
    expect(afterWake('OK docteur'), '');
    expect(afterWake('glycémie 100'), isNull);
    expect(p('explique-moi le parcours'), 'tour');
    expect(p('comment ça marche'), 'tour');
    expect(p('suivant'), 'next');
    expect(p('stop'), 'stop');
  });

  test('erreurs fréquentes de la reconnaissance vocale de Chrome', () {
    expect(p('glycémie sans insuline 9,7 résiste-t-il 29,6'), 'set Glucose=100.0 | set Insulin=9.7 | set Resistin=29.6');
    expect(p('glycémie cent'), 'set Glucose=100.0');
    expect(p('glycémie sans insuline 9,7 resisting 29,6'), 'set Glucose=100.0 | set Insulin=9.7 | set Resistin=29.6'); // entendu au vrai micro
  });
}
