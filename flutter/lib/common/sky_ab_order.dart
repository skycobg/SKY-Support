// SKY: the user's own order of the computers in an address book.

/// [ids] in the user's [order]; the ones that are not in it yet come last, by ID.
List<String> skyOrdered(Iterable<String> ids, List<String> order) {
  final rest = ids.toSet();
  final known = [
    for (final id in order)
      if (rest.remove(id)) id
  ];
  return known + (rest.toList()..sort());
}

/// [ids] with [id] moved to the place of [target], the others closing up.
List<String> skyMoved(List<String> ids, String id, String target) {
  final from = ids.indexOf(id);
  final to = ids.indexOf(target);
  if (from < 0 || to < 0 || from == to) return ids;
  return [...ids]
    ..removeAt(from)
    ..insert(to, id);
}
