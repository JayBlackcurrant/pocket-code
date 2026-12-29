import 'film.dart';
void main() => film('shard0', () => {for (var f = 0; f < 120; f++) f}, raw: '../shard0.raw');
