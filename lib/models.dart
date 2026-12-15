double p(String s) =>
    double.tryParse(s.replaceAll(',', '.').replaceAll(' ', '')) ?? 0;

String fmt(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

String money(num v) {
  final s = v.round().abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '$b đ';
}

class Item {
  String name;
  double l, w, k;
  Item(this.name, this.l, this.w, this.k);
  double get area => l * w * k;
  Map<String, dynamic> toJson() => {'n': name, 'l': l, 'w': w, 'k': k};
  factory Item.fromJson(Map j) => Item(j['n'], (j['l'] as num).toDouble(),
      (j['w'] as num).toDouble(), (j['k'] as num).toDouble());
}

class Extra {
  String name;
  double amount;
  Extra(this.name, this.amount);
  Map<String, dynamic> toJson() => {'n': name, 'a': amount};
  factory Extra.fromJson(Map j) => Extra(j['n'], (j['a'] as num).toDouble());
}

class Project {
  String id;
  String name;
  double designPrice, buildPrice;
  List<Item> items;
  List<Extra> extras;
  int updated;

  Project({
    required this.id,
    this.name = '',
    this.designPrice = 150000,
    this.buildPrice = 6500000,
    List<Item>? items,
    List<Extra>? extras,
    int? updated,
  })  : items = items ?? [],
        extras = extras ?? [],
        updated = updated ?? DateTime.now().millisecondsSinceEpoch;

  double get totalArea => items.fold(0.0, (a, e) => a + e.area);
  double get designCost => totalArea * designPrice;
  double get buildCost => totalArea * buildPrice;
  double get extraCost => extras.fold(0.0, (a, e) => a + e.amount);
  double get grand => designCost + buildCost + extraCost;
  String get title => name.isEmpty ? 'Chưa đặt tên' : name;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'dp': designPrice,
        'bp': buildPrice,
        'items': items.map((e) => e.toJson()).toList(),
        'extras': extras.map((e) => e.toJson()).toList(),
        'u': updated,
      };

  factory Project.fromJson(Map j) => Project(
        id: j['id'],
        name: j['name'] ?? '',
        designPrice: (j['dp'] as num).toDouble(),
        buildPrice: (j['bp'] as num).toDouble(),
        items: (j['items'] as List).map((e) => Item.fromJson(e)).toList(),
        extras: (j['extras'] as List).map((e) => Extra.fromJson(e)).toList(),
        updated: j['u'],
      );

  String quoteText() {
    final b = StringBuffer('BÁO GIÁ: $title\n');
    for (final e in items) {
      b.writeln(
          '- ${e.name}: ${fmt(e.l)} x ${fmt(e.w)} x ${fmt(e.k)} = ${e.area.toStringAsFixed(2)} m²');
    }
    b.writeln('Tổng diện tích xây dựng: ${totalArea.toStringAsFixed(2)} m²');
    b.writeln('Thiết kế (${money(designPrice)}/m²): ${money(designCost)}');
    b.writeln('Xây dựng (${money(buildPrice)}/m²): ${money(buildCost)}');
    for (final e in extras) {
      b.writeln('${e.name}: ${money(e.amount)}');
    }
    b.write('TỔNG CỘNG: ${money(grand)}');
    return b.toString();
  }
}
