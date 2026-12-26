const _letters = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';

/// Unique import prefix for the file at [index]: `_a`..`_z`, `_A`..`_Z`, `_aa`, ...
String importPrefix(int index) {
  var n = index + 1;
  final out = StringBuffer();
  final chars = <String>[];
  while (n > 0) {
    n--;
    chars.add(_letters[n % 52]);
    n ~/= 52;
  }
  out.write('_');
  out.writeAll(chars.reversed);
  return out.toString();
}
