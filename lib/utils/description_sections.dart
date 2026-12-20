// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for description sections.

class DescriptionParts {
  final List<String> paragraphs;

  final List<String> bullets;

  final List<(String, String)> specs;

  final List<DescriptionSection> sections;

  final String? ingredients;

  final List<String> nutrition;

  final List<String> notes;

  const DescriptionParts({
    this.paragraphs = const [],
    this.bullets = const [],
    this.specs = const [],
    this.sections = const [],
    this.ingredients,
    this.nutrition = const [],
    this.notes = const [],
  });

  String get summary => paragraphs.isEmpty ? '' : paragraphs.first;

  bool get hasDetails => paragraphs.isNotEmpty || sections.isNotEmpty;

  static final _bullet = RegExp(r'^(?:[-•*–·▪]|\d{1,2}[.)])\s+(.+)$');
  static final _markdownHeading = RegExp(r'^#{1,6}\s*(.+?)\s*#*$');
  static final _boldLine = RegExp(r'^\*\*(.+?)\*\*:?$');
  static final _spec = RegExp(r"^([A-Za-z][A-Za-z0-9 &/().'-]{0,30}):\s+(.+)$");
  static final _link = RegExp(r'https?://|www\.', caseSensitive: false);
  static final _endsSentence = RegExp(r'[.!?,;]$');

  static const _bulletTitles = {
    'about this item',
    'about the item',
    'about this product',
    'key features',
    'features',
    'highlights',
    'top highlights',
    'key benefits',
    'benefits',
  };
  static const _specTitles = {
    'product details',
    'product specifications',
    'specifications',
    'technical details',
    'item details',
  };
  static const _nutritionTitles = {
    'nutrition',
    'nutritional info',
    'nutritional information',
    'nutrition facts',
    'nutrition information',
  };

  static DescriptionParts parse(String text) {
    final paragraphs = <String>[];
    final bullets = <String>[];
    final specs = <(String, String)>[];
    final sections = <DescriptionSection>[];
    final nutrition = <String>[];
    final notes = <String>[];
    String? ingredients;

    String? title;
    var sectionParagraphs = <String>[];
    var sectionBullets = <String>[];
    final buffer = StringBuffer();

    void flushParagraph() {
      final p = buffer.toString().trim();
      buffer.clear();
      if (p.isEmpty) return;
      if (title == null) {
        paragraphs.add(p);
      } else {
        sectionParagraphs.add(p);
      }
    }

    void closeSection() {
      flushParagraph();
      final t = title;
      if (t != null) {
        final key = _key(t);
        if (_bulletTitles.contains(key)) {
          bullets
            ..addAll(sectionBullets)
            ..addAll(sectionParagraphs);
        } else if (_nutritionTitles.contains(key)) {
          nutrition
            ..addAll(sectionParagraphs)
            ..addAll(sectionBullets);
        } else if (key == 'ingredients') {
          final all = [...sectionParagraphs, ...sectionBullets];
          if (all.isNotEmpty) ingredients = all.join(', ');
        } else if (sectionParagraphs.isNotEmpty || sectionBullets.isNotEmpty) {
          sections.add(
            DescriptionSection(
              title: t,
              paragraphs: sectionParagraphs,
              bullets: sectionBullets,
            ),
          );
        }
      }
      title = null;
      sectionParagraphs = <String>[];
      sectionBullets = <String>[];
    }

    final lines = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((l) => l.trim())
        .toList();

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.isEmpty) {
        flushParagraph();
        continue;
      }
      if (_link.hasMatch(line)) {
        flushParagraph();
        notes.add(line);
        continue;
      }

      final heading = _headingOf(line, lines, i, isFirst: _isFirst(lines, i));
      if (heading != null) {
        closeSection();
        title = heading;
        continue;
      }

      final bullet = _bullet.firstMatch(line);
      if (bullet != null) {
        flushParagraph();
        final point = _plain(bullet.group(1)!);
        if (point.isEmpty) continue;
        if (title == null) {
          bullets.add(point);
        } else {
          sectionBullets.add(point);
        }
        continue;
      }

      final spec = _spec.firstMatch(line);
      if (spec != null) {
        final label = _plain(spec.group(1)!);
        final value = _plain(spec.group(2)!);
        if (_key(label) == 'ingredients') {
          flushParagraph();
          ingredients = value;
          continue;
        }
        final shortLabel = label.split(RegExp(r'\s+')).length <= 4;
        final shortValue = value.length <= 80 && !_endsLikeProse(value);
        if (shortLabel && shortValue) {
          flushParagraph();
          specs.add((label, value));
          continue;
        }
      }

      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(_plain(line));
    }
    closeSection();

    return DescriptionParts(
      paragraphs: paragraphs,
      bullets: bullets,
      specs: specs,
      sections: sections,
      ingredients: ingredients,
      nutrition: nutrition,
      notes: notes,
    );
  }

  static String? _headingOf(
    String line,
    List<String> lines,
    int index, {
    required bool isFirst,
  }) {
    final markdown = _markdownHeading.firstMatch(line);
    if (markdown != null) return _plain(markdown.group(1)!);
    final bold = _boldLine.firstMatch(line);
    if (bold != null) return _plain(bold.group(1)!);

    final bare = line.endsWith(':')
        ? line.substring(0, line.length - 1).trim()
        : line;
    if (bare.isEmpty || _bullet.hasMatch(line)) return null;
    final key = _key(bare);
    if (_bulletTitles.contains(key) ||
        _specTitles.contains(key) ||
        _nutritionTitles.contains(key) ||
        key == 'ingredients') {
      return _plain(bare);
    }

    if (isFirst || bare.contains(':')) return null;
    final words = bare.split(RegExp(r'\s+')).length;
    final short = words <= 5 && bare.length <= 40;
    final capital = RegExp(r'^[A-Z]').hasMatch(bare);
    final sentence = _endsSentence.hasMatch(bare);
    final hasNext = lines.skip(index + 1).any((l) => l.isNotEmpty);
    if (short && capital && !sentence && hasNext) return _plain(bare);
    return null;
  }

  static bool _isFirst(List<String> lines, int index) =>
      lines.take(index).every((l) => l.isEmpty);

  static bool _endsLikeProse(String value) =>
      value.endsWith('.') && value.split(RegExp(r'\s+')).length > 8;

  static String _key(String title) =>
      title.toLowerCase().replaceAll(RegExp(r'[:*#]'), '').trim();

  static String _plain(String text) =>
      text.replaceAll('**', '').replaceAll('__', '').trim();
}

class DescriptionSection {
  final String title;
  final List<String> paragraphs;
  final List<String> bullets;

  const DescriptionSection({
    required this.title,
    this.paragraphs = const [],
    this.bullets = const [],
  });
}
