import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(MaterialApp(
      title: 'Fındık Fiyatları',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF6B4A1F)),
      home: const Home(),
    ));

const locations = ['Giresun', 'Ordu', 'Sakarya', 'Düzce', 'Trabzon', 'Samsun'];
const types = ['Tombul', 'Levant', 'Sivri'];

class Price {
  final String location, type;
  final double value;
  final DateTime date;
  Price(this.location, this.type, this.value, this.date);
  Map<String, dynamic> toJson() =>
      {'l': location, 't': type, 'v': value, 'd': date.toIso8601String()};
  static Price fromJson(Map<String, dynamic> j) => Price(
      j['l'], j['t'], (j['v'] as num).toDouble(), DateTime.parse(j['d']));
}

String day(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Price> prices = [];
  String? filter;
  String chartLocation = locations.first, chartType = types.first;
  String? compare;
  int tab = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final s = (await SharedPreferences.getInstance()).getString('prices');
    if (s == null || !mounted) return;
    setState(() => prices =
        (jsonDecode(s) as List).map((e) => Price.fromJson(e)).toList());
  }

  Future<void> update(List<Price> next) async {
    next.sort((a, b) => b.date.compareTo(a.date));
    setState(() => prices = next);
    (await SharedPreferences.getInstance()).setString(
        'prices', jsonEncode(prices.map((e) => e.toJson()).toList()));
  }

  Widget picker(String label, String? value, List<String> items,
          ValueChanged<String?> onChanged, {String? all}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: DropdownButtonFormField<String?>(
          value: value,
          decoration: InputDecoration(labelText: label),
          items: [
            if (all != null) DropdownMenuItem(value: null, child: Text(all)),
            for (final i in items) DropdownMenuItem(value: i, child: Text(i)),
          ],
          onChanged: onChanged,
        ),
      );

  Future<void> add() async {
    var location = locations.first, type = types.first;
    var date = DateTime.now();
    final text = TextEditingController();
    final result = await showDialog<Price>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Fiyat ekle'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              picker('Lokasyon', location, locations, (v) => location = v!),
              picker('Fındık tipi', type, types, (v) => type = v!),
              TextField(
                controller: text,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Fiyat (TL/kg)'),
              ),
              TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now());
                  if (d != null) setLocal(() => date = d);
                },
                child: Text('Tarih: ${day(date)}'),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Vazgeç')),
            FilledButton(
              onPressed: () {
                final v = double.tryParse(text.text.replaceAll(',', '.'));
                if (v != null && v > 0) {
                  Navigator.pop(context, Price(location, type, v, date));
                }
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    if (result != null) update([...prices, result]);
  }

  Widget list() {
    final rows =
        prices.where((p) => filter == null || p.location == filter).toList();
    return Column(children: [
      picker('Lokasyon filtresi', filter, locations,
          (v) => setState(() => filter = v),
          all: 'Tümü'),
      Expanded(
        child: rows.isEmpty
            ? const Center(child: Text('Kayıt yok. "Fiyat ekle" ile başlayın.'))
            : ListView(
                padding: const EdgeInsets.only(bottom: 88),
                children: [
                  for (final p in rows)
                    ListTile(
                      title: Text('${p.location}, ${p.type}'),
                      subtitle: Text(day(p.date)),
                      trailing: Text('${p.value.toStringAsFixed(2)} TL',
                          style: Theme.of(context).textTheme.titleMedium),
                      onLongPress: () => update([...prices]..remove(p)),
                    ),
                ],
              ),
      ),
    ]);
  }

  List<Price> series(String location) => prices
      .where((p) => p.location == location && p.type == chartType)
      .toList()
      .reversed
      .toList();

  Widget chart() {
    final a = series(chartLocation);
    final b = compare == null ? <Price>[] : series(compare!);
    return ListView(padding: const EdgeInsets.only(bottom: 88), children: [
      picker('Lokasyon', chartLocation, locations,
          (v) => setState(() => chartLocation = v!)),
      picker('Karşılaştır', compare, locations,
          (v) => setState(() => compare = v),
          all: 'Yok'),
      picker('Fındık tipi', chartType, types,
          (v) => setState(() => chartType = v!)),
      Padding(
        padding: const EdgeInsets.all(16),
        child: a.isEmpty && b.isEmpty
            ? const Text('Bu seçim için kayıt yok.')
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                    height: 240,
                    width: double.infinity,
                    child: CustomPaint(painter: Lines(a, b))),
                const SizedBox(height: 8),
                Text('Kahverengi: $chartLocation'
                    '${compare == null ? '' : ', yeşil: $compare'}'),
              ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Fındık Fiyatları')),
        body: tab == 0 ? list() : chart(),
        floatingActionButton: FloatingActionButton.extended(
            onPressed: add,
            icon: const Icon(Icons.add),
            label: const Text('Fiyat ekle')),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.list), label: 'Liste'),
            NavigationDestination(icon: Icon(Icons.show_chart), label: 'Grafik'),
          ],
        ),
      );
}

class Lines extends CustomPainter {
  final List<Price> a, b;
  Lines(this.a, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    final all = [...a, ...b];
    final values = all.map((p) => p.value);
    final times = all.map((p) => p.date.millisecondsSinceEpoch);
    final low = values.reduce(min), high = values.reduce(max);
    final start = times.reduce(min), end = times.reduce(max);

    void label(String s, Offset o, {bool right = false}) {
      final t = TextPainter(
          text: TextSpan(
              text: s,
              style: const TextStyle(color: Colors.black87, fontSize: 12)),
          textDirection: TextDirection.ltr)
        ..layout();
      t.paint(canvas, right ? o - Offset(t.width, 0) : o);
    }

    void draw(List<Price> list, Color color) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = 3;
      Offset? last;
      for (final p in list) {
        final x = end == start
            ? size.width / 2
            : 6 +
                (p.date.millisecondsSinceEpoch - start) /
                    (end - start) *
                    (size.width - 12);
        final y = high == low
            ? size.height / 2
            : 24 + (high - p.value) / (high - low) * (size.height - 52);
        final point = Offset(x, y);
        if (last != null) canvas.drawLine(last, point, paint);
        canvas.drawCircle(point, 4, paint);
        last = point;
      }
    }

    draw(a, const Color(0xFF6B4A1F));
    draw(b, const Color(0xFF2E7D32));
    label('En yüksek ${high.toStringAsFixed(2)} TL', Offset.zero);
    label('En düşük ${low.toStringAsFixed(2)} TL', Offset(size.width, 0),
        right: true);
    label(day(DateTime.fromMillisecondsSinceEpoch(start)),
        Offset(0, size.height - 16));
    label(day(DateTime.fromMillisecondsSinceEpoch(end)),
        Offset(size.width, size.height - 16),
        right: true);
  }

  @override
  bool shouldRepaint(covariant Lines old) => true;
}

