import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'pdf_export.dart';

void main() => runApp(const App());

// Hệ số diện tích mặc định (vẫn sửa được khi nhập)
const Map<String, double> presets = {
  'Móng': 0.5,
  'Tầng trệt': 1,
  'Lầu': 1,
  'Mái BTCT': 0.5,
  'Mái ngói': 0.7,
  'Sân': 0.5,
  'Ban công': 0.7,
};

Widget field(TextEditingController c, String label,
        {bool number = false, ValueChanged<String>? onChanged}) =>
    Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: c,
        onChanged: onChanged,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
            labelText: label, border: const OutlineInputBorder()),
      ),
    );

Future<String?> askName(BuildContext context, String title,
    [String init = '']) {
  final c = TextEditingController(text: init);
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: field(c, 'Tên công trình / khách hàng'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Huỷ')),
        FilledButton(
            onPressed: () => Navigator.pop(d, c.text.trim()),
            child: const Text('OK')),
      ],
    ),
  );
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Tính giá xây dựng',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const ListScreen(),
      );
}

// ───────────────────────── Danh sách công trình ─────────────────────────

class ListScreen extends StatefulWidget {
  const ListScreen({super.key});
  @override
  State<ListScreen> createState() => _ListState();
}

class _ListState extends State<ListScreen> {
  List<Project> projects = [];
  SharedPreferences? prefs;
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    prefs = await SharedPreferences.getInstance();
    final s = prefs!.getString('projects_v2');
    if (s != null) {
      projects = (jsonDecode(s) as List).map((e) => Project.fromJson(e)).toList();
      projects.sort((a, b) => b.updated.compareTo(a.updated));
    }
    setState(() => loaded = true);
  }

  void _save() => prefs?.setString(
      'projects_v2', jsonEncode(projects.map((e) => e.toJson()).toList()));

  Future<void> _open(Project pr) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => EditorScreen(project: pr, onSave: _save)));
    projects.sort((a, b) => b.updated.compareTo(a.updated));
    setState(() {});
  }

  Future<void> _new() async {
    final n = await askName(context, 'Công trình mới');
    if (n == null) return;
    final last = projects.isEmpty ? null : projects.first;
    final pr = Project(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: n,
      designPrice: last?.designPrice ?? 150000,
      buildPrice: last?.buildPrice ?? 6500000,
    );
    projects.insert(0, pr);
    _save();
    if (mounted) _open(pr);
  }

  void _duplicate(Project src) {
    final c = Project.fromJson(jsonDecode(jsonEncode(src.toJson())));
    c.id = DateTime.now().microsecondsSinceEpoch.toString();
    c.name = '${src.title} (bản sao)';
    c.updated = DateTime.now().millisecondsSinceEpoch;
    projects.insert(0, c);
    _save();
    setState(() {});
  }

  Future<void> _delete(Project pr) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Xoá "${pr.title}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true), child: const Text('Xoá')),
        ],
      ),
    );
    if (ok == true) {
      projects.remove(pr);
      _save();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Công trình')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _new,
        icon: const Icon(Icons.add),
        label: const Text('Công trình mới'),
      ),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : projects.isEmpty
              ? const Center(child: Text('Chưa có công trình. Bấm "Công trình mới".'))
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 88),
                  itemCount: projects.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final pr = projects[i];
                    return ListTile(
                      title: Text(pr.title),
                      subtitle: Text(
                          '${pr.totalArea.toStringAsFixed(1)} m² · ${money(pr.grand)}'),
                      onTap: () => _open(pr),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'dup') _duplicate(pr);
                          if (v == 'del') _delete(pr);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'dup', child: Text('Nhân bản')),
                          PopupMenuItem(value: 'del', child: Text('Xoá')),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

// ───────────────────────── Màn hình nhập liệu ─────────────────────────

class EditorScreen extends StatefulWidget {
  final Project project;
  final VoidCallback onSave;
  const EditorScreen({super.key, required this.project, required this.onSave});
  @override
  State<EditorScreen> createState() => _EditorState();
}

class _EditorState extends State<EditorScreen> {
  Project get pr => widget.project;
  late final name = TextEditingController(text: pr.name);
  late final designCtl = TextEditingController(text: fmt(pr.designPrice));
  late final buildCtl = TextEditingController(text: fmt(pr.buildPrice));

  void _changed() {
    pr.name = name.text.trim();
    pr.designPrice = p(designCtl.text);
    pr.buildPrice = p(buildCtl.text);
    pr.updated = DateTime.now().millisecondsSinceEpoch;
    widget.onSave();
    setState(() {});
  }

  Future<Item?> itemDialog([Item? init]) {
    final n = TextEditingController(text: init?.name ?? '');
    final l = TextEditingController(text: init == null ? '' : fmt(init.l));
    final w = TextEditingController(text: init == null ? '' : fmt(init.w));
    final k = TextEditingController(text: init == null ? '1' : fmt(init.k));
    return showDialog<Item>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(init == null ? 'Thêm hạng mục' : 'Sửa hạng mục'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 6, children: [
              for (final e in presets.entries)
                ActionChip(
                    label: Text(e.key),
                    onPressed: () {
                      n.text = e.key;
                      k.text = fmt(e.value);
                    }),
            ]),
            field(n, 'Tên'),
            field(l, 'Dài (m)', number: true),
            field(w, 'Rộng (m)', number: true),
            field(k, 'Hệ số', number: true),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(
                  c,
                  Item(n.text.trim().isEmpty ? 'Hạng mục' : n.text.trim(),
                      p(l.text), p(w.text), p(k.text))),
              child: const Text('Lưu')),
        ],
      ),
    );
  }

  Future<Extra?> extraDialog() {
    final n = TextEditingController();
    final a = TextEditingController();
    return showDialog<Extra>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Thêm khoản phát sinh'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          field(n, 'Tên khoản (ép cọc, hồ bơi...)'),
          field(a, 'Số tiền (đ)', number: true),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(
                  c,
                  Extra(n.text.trim().isEmpty ? 'Phát sinh' : n.text.trim(),
                      p(a.text))),
              child: const Text('Lưu')),
        ],
      ),
    );
  }

  Future<void> _pdf() async {
    try {
      await exportPdf(pr);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không xuất được PDF: $e')));
    }
  }

  Widget section(String t, {Widget? action}) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 4),
        child: Row(children: [
          Expanded(
              child: Text(t, style: Theme.of(context).textTheme.titleMedium)),
          if (action != null) action,
        ]),
      );

  Widget _row(String a, String b, {bool bold = false}) {
    final st = TextStyle(
        fontSize: bold ? 18 : 15,
        fontWeight: bold ? FontWeight.bold : FontWeight.normal);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(a, style: st),
        Text(b, style: st),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(pr.title)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        field(name, 'Tên công trình / khách hàng', onChanged: (_) => _changed()),
        section('Diện tích',
            action: TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Thêm'),
                onPressed: () async {
                  final r = await itemDialog();
                  if (r != null) {
                    pr.items.add(r);
                    _changed();
                  }
                })),
        if (pr.items.isEmpty)
          const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Chưa có hạng mục. Bấm "Thêm" để nhập.')),
        for (var i = 0; i < pr.items.length; i++)
          Dismissible(
            key: ObjectKey(pr.items[i]),
            background: Container(color: Colors.red.shade200),
            onDismissed: (_) {
              pr.items.removeAt(i);
              _changed();
            },
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(pr.items[i].name),
              subtitle: Text(
                  '${fmt(pr.items[i].l)} × ${fmt(pr.items[i].w)} × hệ số ${fmt(pr.items[i].k)}'),
              trailing: Text('${pr.items[i].area.toStringAsFixed(2)} m²',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              onTap: () async {
                final r = await itemDialog(pr.items[i]);
                if (r != null) {
                  pr.items[i] = r;
                  _changed();
                }
              },
            ),
          ),
        section('Đơn giá (đ/m²)'),
        field(designCtl, 'Đơn giá thiết kế', number: true, onChanged: (_) => _changed()),
        field(buildCtl, 'Đơn giá xây dựng', number: true, onChanged: (_) => _changed()),
        section('Chi phí phát sinh',
            action: TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Thêm'),
                onPressed: () async {
                  final r = await extraDialog();
                  if (r != null) {
                    pr.extras.add(r);
                    _changed();
                  }
                })),
        for (var i = 0; i < pr.extras.length; i++)
          Dismissible(
            key: ObjectKey(pr.extras[i]),
            background: Container(color: Colors.red.shade200),
            onDismissed: (_) {
              pr.extras.removeAt(i);
              _changed();
            },
            child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(pr.extras[i].name),
                trailing: Text(money(pr.extras[i].amount))),
          ),
        const SizedBox(height: 16),
        Card(
          color: cs.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _row('Tổng diện tích xây dựng',
                  '${pr.totalArea.toStringAsFixed(2)} m²'),
              _row('Thiết kế', money(pr.designCost)),
              _row('Xây dựng', money(pr.buildCost)),
              _row('Phát sinh', money(pr.extraCost)),
              const Divider(),
              _row('TỔNG CỘNG', money(pr.grand), bold: true),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('Sao chép'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: pr.quoteText()));
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Đã sao chép báo giá')));
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Xuất PDF'),
              onPressed: _pdf,
            ),
          ),
        ]),
      ]),
    );
  }
}
