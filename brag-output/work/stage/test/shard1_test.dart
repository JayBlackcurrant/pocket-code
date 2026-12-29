import 'film.dart';
void main() => film('shard1', () => {for (var f = 120; f < 240; f++) f}, raw: '../shard1.raw');
