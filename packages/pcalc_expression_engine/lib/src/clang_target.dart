enum ClangTarget {
  little32(false, false),
  little64(true, false),
  big32(false, true),
  big64(true, true);

  const ClangTarget(this.lp64, this.bigEndian);
  final bool lp64;
  final bool bigEndian;

  ClangTarget withOptions({bool? lp64, bool? bigEndian}) => values.firstWhere(
    (t) =>
        t.lp64 == (lp64 ?? this.lp64) &&
        t.bigEndian == (bigEndian ?? this.bigEndian),
  );
}
