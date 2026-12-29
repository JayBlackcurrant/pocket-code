import 'dart:io';
import 'film.dart';
void main() => film('stills', () => File('../stills/want.txt').readAsStringSync().trim().split(RegExp(r'\s+')).map(int.parse).toSet());
