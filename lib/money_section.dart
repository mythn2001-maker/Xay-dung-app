import 'package:flutter/material.dart';
import 'config.dart';
import 'models.dart';
import 'ui.dart';

const cats = expenseCats;

Future<Expense?> editEntry(BuildContext context, Project pr, bool income,
    [Expense? init]) {
  final n = TextEditingController(text: init?.name ?? '');
  final a = TextEditingController(text: init == null ? '' : group(init.amount));
  var date = init == null
      ? DateTime.now()
      : DateTime.fromMillisecondsSinceEpoch(init.date);
  var cat = init?.cat ?? 'Khác';
  final pays = cfg.payments;
  final amts = splitPayments(pr.buildPayable, [for (final e in pays) e.value]);
  return showDialog<Expense>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: Text(income ? 'Khoản thu' : 'Khoản chi'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 6, children: [
              if (income)
                for (var i = 0; i < pays.length; i++)
                  ActionChip(
                      label: Text(pays[i].key),
                      onPressed: () {
                        n.text = pays[i].key;
                        a.text = group(amts[i]);
                      })
              else
                for (final k in cats)
                  ChoiceChip(
                      label: Text(k),
                      selected: cat == k,
                      onSelected: (_) => setS(() => cat = k)),
            ]),
            field(n, 'Nội dung'),
            field(a, 'Số tiền (đ)', money: true),
            TextButton.icon(
                icon: const Icon(Icons.event),
                label: Text(dmyDate(date)),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: c,
                      initialDate: date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2040));
                  if (d != null) setS(() => date = d);
                }),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(
                  c,
                  Expense(
                      n.text.trim().isEmpty
                          ? (income ? 'Thu tiền' : cat)
                          : n.text.trim(),
                      pm(a.text),
                      date.millisecondsSinceEpoch,
                      cat)),
              child: const Text('Lưu')),
        ],
      ),
    ),
  );
}

// Hộp thoại đặt dự toán chi theo nhóm; trả về null nếu huỷ
Future<Map<String, double>?> showBudgetDialog(BuildContext context, Project pr) {
  final ctl = {
    for (final k in cats)
      k: TextEditingController(
          text: (pr.budget[k] ?? 0) > 0 ? group(pr.budget[k]!) : '')
  };
  return showDialog<Map<String, double>>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Dự toán chi'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text(
              'Đặt số tiền dự kiến chi cho từng nhóm, để trống nếu không theo dõi. '
              'App cảnh báo khi đã chi từ 80% và khi vượt dự toán.',
              style: TextStyle(fontSize: 13)),
          for (final k in cats) field(ctl[k]!, '$k (đ)', money: true),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
        FilledButton(
            onPressed: () => Navigator.pop(c, {
                  for (final k in cats)
                    if (pm(ctl[k]!.text) > 0) k: pm(ctl[k]!.text)
                }),
            child: const Text('Lưu')),
      ],
    ),
  );
}

// Báo ngay khi một khoản chi làm nhóm vượt hoặc gần chạm dự toán
void _budgetAlert(BuildContext context, Project pr, String cat, BudgetLevel before) {
  if (!context.mounted) return;
  final after = pr.budgetLevelOf(cat);
  String? msg;
  var color = Colors.orange.shade800;
  if (after == BudgetLevel.over) {
    msg = 'Vượt dự toán $cat: ${money(pr.spentIn(cat) - (pr.budget[cat] ?? 0))}';
    color = Colors.red.shade700;
  } else if (after == BudgetLevel.warn && before == BudgetLevel.ok) {
    final pct = (pr.spentIn(cat) / (pr.budget[cat] ?? 1) * 100).round();
    msg = 'Đã chi $pct% dự toán $cat';
  }
  if (msg == null) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
}

class MoneySection extends StatelessWidget {
  final Project pr;
  final VoidCallback changed;
  const MoneySection({super.key, required this.pr, required this.changed});

  List<Widget> _list(BuildContext context, List<Expense> list, bool income) => [
        sectionTitle(context, income ? 'Thu tiền khách' : 'Chi phí',
            action: TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Thêm'),
                onPressed: () async {
                  final r = await editEntry(context, pr, income);
                  if (r != null) {
                    final before = pr.budgetLevelOf(r.cat);
                    list.add(r);
                    changed();
                    if (!income && context.mounted) {
                      _budgetAlert(context, pr, r.cat, before);
                    }
                  }
                })),
        for (var i = 0; i < list.length; i++)
          Dismissible(
            key: ObjectKey(list[i]),
            background: Container(color: Colors.red.shade200),
            onDismissed: (_) => removeWithUndo(context, list, i, changed),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(list[i].name),
              subtitle: Text(
                  '${dmyDate(DateTime.fromMillisecondsSinceEpoch(list[i].date))}'
                  '${income ? '' : ' · ${list[i].cat}'}'),
              trailing: Text(money(list[i].amount)),
              onTap: () async {
                final r = await editEntry(context, pr, income, list[i]);
                if (r != null) {
                  final before = pr.budgetLevelOf(r.cat);
                  list[i] = r;
                  changed();
                  if (!income && context.mounted) {
                    _budgetAlert(context, pr, r.cat, before);
                  }
                }
              },
            ),
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final got = pr.receipts.fold(0.0, (a, e) => a + e.amount);
    final cash = got - pr.spent;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sectionTitle(context, 'Dòng tiền',
          action: TextButton.icon(
              icon: const Icon(Icons.savings_outlined),
              label: const Text('Dự toán chi'),
              onPressed: () async {
                final r = await showBudgetDialog(context, pr);
                if (r != null) {
                  pr.budget = r;
                  changed();
                }
              })),
      if (pr.overBudget.isNotEmpty)
        Card(
          color: Colors.red.shade50,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
                'Vượt dự toán chi: ${pr.overBudget.entries.map((e) => '${e.key} (+${money(e.value)})').join(', ')}',
                style: TextStyle(
                    color: Colors.red.shade800, fontWeight: FontWeight.bold)),
          ),
        ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            moneyRow('Giá trị thi công', money(pr.buildPayable)),
            moneyRow('Đã thu', money(got)),
            moneyRow('Còn phải thu', money(pr.buildPayable - got)),
            moneyRow('Đã chi', money(pr.spent)),
            for (final k in cats)
              if (pr.expenses.any((e) => e.cat == k) || (pr.budget[k] ?? 0) > 0)
                moneyRow(
                    '   $k',
                    (pr.budget[k] ?? 0) > 0
                        ? '${money(pr.spentIn(k))} / ${money(pr.budget[k]!)}'
                        : money(pr.spentIn(k)),
                    color: switch (pr.budgetLevelOf(k)) {
                      BudgetLevel.over => Colors.red,
                      BudgetLevel.warn => Colors.orange.shade800,
                      _ => null,
                    }),
            const Divider(),
            moneyRow(cash < 0 ? 'Đang âm vốn' : 'Đang dư', money(cash),
                bold: true, color: cash < 0 ? Colors.red : null),
          ]),
        ),
      ),
      ..._list(context, pr.receipts, true),
      ..._list(context, pr.expenses, false),
    ]);
  }
}
