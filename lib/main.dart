import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'firebase_options.dart';

const navy = Color(0xFF101B33);
const panel = Color(0xFF192844);
const accent = Color(0xFF58A6FF);
const muted = Color(0xFF9BAAC3);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const APMApp());
}

class APMApp extends StatelessWidget {
  const APMApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'APM Züccaciye',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: navy,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark),
      appBarTheme: const AppBarTheme(backgroundColor: navy, elevation: 0),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: panel,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: accent)),
        labelStyle: const TextStyle(color: muted),
      ),
      cardTheme: CardThemeData(color: panel, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
      useMaterial3: true,
    ),
    home: const AuthGate(),
  );
}

final auth = FirebaseAuth.instance;
final db = FirebaseFirestore.instance;
final storage = FirebaseStorage.instance;

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: auth.authStateChanges(),
    builder: (context, snap) {
      if (snap.connectionState == ConnectionState.waiting) return const LoadingPage();
      if (snap.data == null) return const LoginPage();
      return RoleGate(user: snap.data!);
    },
  );
}

class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class RoleGate extends StatelessWidget {
  final User user;
  const RoleGate({super.key, required this.user});
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    stream: db.collection('users').doc(user.uid).snapshots(),
    builder: (context, snap) {
      if (snap.connectionState == ConnectionState.waiting) return const LoadingPage();
      final data = snap.data?.data();
      if (data == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Hesap yetkilendirmesi')),
          body: Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_outline, size: 48, color: accent),
              const SizedBox(height: 12),
              const Text('Hesabınız henüz bir yönetici tarafından yetkilendirilmedi.', textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text('UID: ${user.uid}', style: const TextStyle(color: muted, fontSize: 12), textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton.tonal(onPressed: () => auth.signOut(), child: const Text('Çıkış yap')),
            ]),
          )),
        );
      }
      if (data['active'] == false) {
        return Scaffold(appBar: AppBar(title: const Text('Hesap kapalı')), body: const Center(child: Text('Bu kullanıcı hesabı devre dışı bırakılmış.')));
      }
      return HomePage(user: user, profile: data);
    },
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(), password = TextEditingController();
  bool busy = false, hide = true;
  String? error;
  Future<void> login() async {
    if (email.text.trim().isEmpty || password.text.isEmpty) return;
    setState(() { busy = true; error = null; });
    try { await auth.signInWithEmailAndPassword(email: email.text.trim(), password: password.text); }
    on FirebaseAuthException catch (e) { setState(() => error = authMessage(e)); }
    catch (e) { setState(() => error = 'Giriş yapılamadı: $e'); }
    if (mounted) setState(() => busy = false);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(width: 82, height: 82, decoration: BoxDecoration(color: accent.withOpacity(.15), borderRadius: BorderRadius.circular(24)), child: const Icon(Icons.storefront_rounded, size: 44, color: accent)),
        const SizedBox(height: 24),
        const Text('APM ZÜCCACİYE', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
        const SizedBox(height: 6),
        const Text('Ürün • Fiyat • Stok Yönetimi', style: TextStyle(color: muted)),
        const SizedBox(height: 32),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'E-posta / kullanıcı hesabı', prefixIcon: Icon(Icons.person_outline))),
        const SizedBox(height: 14),
        TextField(controller: password, obscureText: hide, onSubmitted: (_) => login(), decoration: InputDecoration(labelText: 'Şifre', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(onPressed: () => setState(() => hide = !hide), icon: Icon(hide ? Icons.visibility : Icons.visibility_off)))),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
        const SizedBox(height: 22),
        FilledButton(onPressed: busy ? null : login, style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)), child: busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('GİRİŞ YAP')),
        const SizedBox(height: 14),
        const Text('Hesap oluşturma işlemi yönetici tarafından yapılır.', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12)),
      ]),
    )))),
  );
}

String authMessage(FirebaseAuthException e) {
  switch (e.code) {
    case 'user-not-found': case 'invalid-credential': case 'wrong-password': return 'E-posta veya şifre hatalı.';
    case 'invalid-email': return 'Geçerli bir e-posta adresi girin.';
    case 'too-many-requests': return 'Çok fazla deneme yapıldı. Biraz sonra tekrar deneyin.';
    default: return e.message ?? 'Giriş hatası.';
  }
}

class HomePage extends StatefulWidget {
  final User user; final Map<String, dynamic> profile;
  const HomePage({super.key, required this.user, required this.profile});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  int tab = 0;
  bool get admin => widget.profile['role'] == 'admin';
  bool can(String key) => admin || (widget.profile['permissions'] is Map && widget.profile['permissions'][key] == true);
  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      SearchPage(),
      if (can('products')) const ProductsPage(),
      if (can('stock')) const StockPage(),
      if (admin) const UsersPage(),
    ];
    final destinations = <NavigationDestination>[
      const NavigationDestination(icon: Icon(Icons.search), label: 'Ürün bul'),
      if (can('products')) const NavigationDestination(icon: Icon(Icons.inventory_2_outlined), label: 'Ürünler'),
      if (can('stock')) const NavigationDestination(icon: Icon(Icons.warehouse_outlined), label: 'Stok'),
      if (admin) const NavigationDestination(icon: Icon(Icons.people_outline), label: 'Kullanıcılar'),
    ];
    final selectedPage = tab.clamp(0, pages.length - 1);
    return Scaffold(
      appBar: AppBar(
        title: const Text('APM Züccaciye', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [Padding(padding: const EdgeInsets.only(right: 8), child: Center(child: Text(widget.profile['name'] ?? 'Kullanıcı', style: const TextStyle(color: muted)))), IconButton(tooltip: 'Çıkış yap', onPressed: () => auth.signOut(), icon: const Icon(Icons.logout))],
      ),
      body: IndexedStack(index: selectedPage, children: pages),
      bottomNavigationBar: NavigationBar(selectedIndex: selectedPage, onDestinationSelected: (v) => setState(() => tab = v), destinations: destinations),
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}
class _SearchPageState extends State<SearchPage> {
  final search = TextEditingController();
  String term = '';
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.all(16), child: Column(children: [
    Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF203B66), Color(0xFF172943)]), borderRadius: BorderRadius.circular(20)), child: const Row(children: [
      Icon(Icons.qr_code_scanner, size: 38, color: accent), SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Ürün fiyatını hemen bul', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), SizedBox(height: 4), Text('Barkod okut veya ürün adını yaz', style: TextStyle(color: muted, fontSize: 12))]))
    ])),
    const SizedBox(height: 16),
    TextField(controller: search, onChanged: (v) => setState(() => term = v.trim()), decoration: InputDecoration(hintText: 'Ürün adı veya barkod...', prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(tooltip: 'Kamerayla barkod okut', onPressed: () async {
      final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const ScannerPage()));
      if (code != null && mounted) { search.text = code; setState(() => term = code); }
    }, icon: const Icon(Icons.qr_code_scanner, color: accent)))),
    const SizedBox(height: 12),
    Expanded(child: term.isEmpty ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.manage_search, size: 58, color: muted), SizedBox(height: 12), Text('Aramak için ürün adı veya barkod girin', style: TextStyle(color: muted))])) : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('products').where('searchTokens', arrayContains: term.toLowerCase()).limit(30).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Arama hatası: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('Ürün bulunamadı.', style: TextStyle(color: muted)));
        return ListView.separated(itemCount: docs.length, separatorBuilder: (_, __) => const SizedBox(height: 8), itemBuilder: (context, i) => ProductResult(data: docs[i].data()));
      },
    ))
  ]));
}

class ProductResult extends StatelessWidget {
  final Map<String, dynamic> data;
  const ProductResult({super.key, required this.data});
  @override
  Widget build(BuildContext context) {
    final price = (data['price'] as num?)?.toDouble() ?? 0;
    final discount = (data['discountPrice'] as num?)?.toDouble();
    final hasDiscount = discount != null && discount > 0 && discount < price;
    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
      ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 72, height: 72, child: data['imageUrl'] != null && data['imageUrl'] != '' ? Image.network(data['imageUrl'], fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.inventory_2, size: 36, color: muted)) : const Icon(Icons.inventory_2, size: 36, color: muted))),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(data['name'] ?? 'İsimsiz ürün', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 4), Text('Barkod: ${data['barcode'] ?? '-'}', style: const TextStyle(color: muted, fontSize: 12)),
        Text('Stok: ${data['stock'] ?? 0}', style: const TextStyle(color: muted, fontSize: 12)),
      ])),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        if (hasDiscount) Text('${price.toStringAsFixed(2)} ₺', style: const TextStyle(color: muted, decoration: TextDecoration.lineThrough, fontSize: 12)),
        Text('${(hasDiscount ? discount : price)!.toStringAsFixed(2)} ₺', style: const TextStyle(color: Color(0xFF71D7A2), fontSize: 19, fontWeight: FontWeight.w900)),
        if (hasDiscount) const Text('İNDİRİMLİ', style: TextStyle(color: Color(0xFFFFC56D), fontSize: 10, fontWeight: FontWeight.bold)),
      ])
    ])));
  }
}

class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key});
  @override
  State<ScannerPage> createState() => _ScannerPageState();
}
class _ScannerPageState extends State<ScannerPage> {
  bool done = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Barkod okut')),
    body: Stack(children: [
      MobileScanner(onDetect: (capture) {
        if (done) return;
        final code = capture.barcodes.isNotEmpty ? capture.barcodes.first.rawValue : null;
        if (code != null && code.isNotEmpty) { done = true; Navigator.pop(context, code); }
      }),
      Center(child: Container(width: 270, height: 170, decoration: BoxDecoration(border: Border.all(color: accent, width: 3), borderRadius: BorderRadius.circular(18)))),
      const Positioned(bottom: 48, left: 20, right: 20, child: Text('Barkodu çerçevenin içine hizalayın', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, shadows: [Shadow(blurRadius: 8, color: Colors.black)]))),
    ]),
  );
}

class ProductsPage extends StatelessWidget {
  const ProductsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: FloatingActionButton.extended(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductFormPage())), icon: const Icon(Icons.add), label: const Text('Ürün ekle')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('products').orderBy('name').snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Hata: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        if (snap.data!.docs.isEmpty) return const Center(child: Text('Henüz ürün eklenmemiş.'));
        return ListView.builder(padding: const EdgeInsets.fromLTRB(12, 8, 12, 90), itemCount: snap.data!.docs.length, itemBuilder: (context, i) {
          final doc = snap.data!.docs[i];
          final d = doc.data();
          return Card(child: ListTile(
            leading: const CircleAvatar(backgroundColor: navy, child: Icon(Icons.inventory_2, color: accent)),
            title: Text(d['name'] ?? ''),
            subtitle: Text('${d['barcode'] ?? 'Barkodsuz'} • Stok: ${d['stock'] ?? 0}'),
            trailing: Text('${((d['price'] as num?) ?? 0).toStringAsFixed(2)} ₺', style: const TextStyle(fontWeight: FontWeight.bold)),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductFormPage(id: doc.id, initial: d))),
          ));
        });
      },
    ),
  );
}

class ProductFormPage extends StatefulWidget {
  final String? id; final Map<String, dynamic>? initial;
  const ProductFormPage({super.key, this.id, this.initial});
  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}
class _ProductFormPageState extends State<ProductFormPage> {
  final name = TextEditingController(), barcode = TextEditingController(), category = TextEditingController(), price = TextEditingController(), discount = TextEditingController(), stock = TextEditingController(), description = TextEditingController();
  XFile? picked;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    if (d != null) {
      name.text = d['name'] ?? ''; barcode.text = d['barcode'] ?? ''; category.text = d['category'] ?? '';
      price.text = '${d['price'] ?? ''}'; discount.text = '${d['discountPrice'] ?? ''}';
      stock.text = '${d['stock'] ?? 0}'; description.text = d['description'] ?? '';
    }
  }
  Future<void> chooseImage() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1400);
    if (x != null) setState(() => picked = x);
  }
  List<String> tokens(String n, String b) {
    final values = <String>{n.toLowerCase().trim(), b.trim()};
    for (final word in n.toLowerCase().split(RegExp(r'\s+'))) { if (word.length >= 2) values.add(word); }
    return values.where((e) => e.isNotEmpty).toList();
  }
  Future<void> save() async {
    final p = double.tryParse(price.text.replaceAll(',', '.'));
    final s = int.tryParse(stock.text) ?? 0;
    final dp = double.tryParse(discount.text.replaceAll(',', '.'));
    if (name.text.trim().isEmpty || p == null || p < 0) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ürün adı ve geçerli satış fiyatı zorunludur.'))); return; }
    setState(() => busy = true);
    try {
      String imageUrl = widget.initial?['imageUrl'] ?? '';
      if (picked != null) {
        final ref = storage.ref('product_images/${DateTime.now().millisecondsSinceEpoch}_${picked!.name}');
        await ref.putFile(File(picked!.path));
        imageUrl = await ref.getDownloadURL();
      }
      final b = barcode.text.trim(), n = name.text.trim();
      final data = {
        'name': n, 'barcode': b, 'category': category.text.trim(), 'price': p,
        'discountPrice': dp, 'stock': s, 'description': description.text.trim(),
        'imageUrl': imageUrl, 'searchTokens': tokens(n, b),
        'updatedAt': FieldValue.serverTimestamp(), 'updatedBy': auth.currentUser!.uid,
      };
      if (widget.id == null) {
        data['createdAt'] = FieldValue.serverTimestamp();
        await db.collection('products').add(data);
      } else {
        await db.collection('products').doc(widget.id).update(data);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kaydedilemedi: $e')));
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> delete() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const Text('Ürün silinsin mi?'), content: const Text('Bu işlem geri alınamaz.'), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil'))]));
    if (ok == true) { await db.collection('products').doc(widget.id).delete(); if (mounted) Navigator.pop(context); }
  }
  Widget field(TextEditingController c, String label, {TextInputType type = TextInputType.text}) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: c, keyboardType: type, decoration: InputDecoration(labelText: label)));
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.id == null ? 'Yeni ürün' : 'Ürünü düzenle'), actions: [if (widget.id != null) IconButton(onPressed: delete, icon: const Icon(Icons.delete_outline, color: Colors.redAccent))]),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      GestureDetector(onTap: chooseImage, child: Container(height: 150, decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)), child: picked != null ? ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.file(File(picked!.path), fit: BoxFit.cover)) : widget.initial?['imageUrl'] != null && widget.initial?['imageUrl'] != '' ? ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.network(widget.initial!['imageUrl'], fit: BoxFit.cover)) : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_a_photo_outlined, size: 36, color: accent), SizedBox(height: 8), Text('Ürün fotoğrafı ekle')]))),
      const SizedBox(height: 18),
      field(name, 'Ürün adı *'), field(barcode, 'Barkod'), field(category, 'Kategori'),
      Row(children: [Expanded(child: field(price, 'Satış fiyatı (₺) *', type: const TextInputType.numberWithOptions(decimal: true))), const SizedBox(width: 10), Expanded(child: field(discount, 'İndirimli fiyat (₺)', type: const TextInputType.numberWithOptions(decimal: true)))]),
      field(stock, 'Stok miktarı', type: TextInputType.number), field(description, 'Açıklama / not'),
      const SizedBox(height: 8),
      FilledButton(onPressed: busy ? null : save, style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)), child: busy ? const CircularProgressIndicator() : const Text('KAYDET')),
    ]),
  );
}

class StockPage extends StatelessWidget {
  const StockPage({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: db.collection('products').orderBy('name').snapshots(),
    builder: (context, snap) {
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      return ListView(padding: const EdgeInsets.all(12), children: snap.data!.docs.map((doc) {
        final d = doc.data();
        return Card(child: ListTile(
          title: Text(d['name'] ?? ''),
          subtitle: Text('Mevcut stok: ${d['stock'] ?? 0}'),
          trailing: IconButton(icon: const Icon(Icons.add_box_outlined, color: accent), onPressed: () => showDialog(context: context, builder: (_) => StockDialog(id: doc.id, name: d['name'] ?? '', current: (d['stock'] as num?)?.toInt() ?? 0))),
        ));
      }).toList());
    },
  );
}

class StockDialog extends StatefulWidget {
  final String id, name; final int current;
  const StockDialog({super.key, required this.id, required this.name, required this.current});
  @override
  State<StockDialog> createState() => _StockDialogState();
}
class _StockDialogState extends State<StockDialog> {
  final qty = TextEditingController();
  bool add = true;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('${widget.name} • Stok işlemi'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('Mevcut stok: ${widget.current}'),
      const SizedBox(height: 12),
      SegmentedButton<bool>(segments: const [ButtonSegment(value: true, label: Text('Stok ekle'), icon: Icon(Icons.add)), ButtonSegment(value: false, label: Text('Stok düş'), icon: Icon(Icons.remove))], selected: {add}, onSelectionChanged: (v) => setState(() => add = v.first)),
      const SizedBox(height: 12),
      TextField(controller: qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Miktar')),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
      FilledButton(onPressed: () async {
        final n = int.tryParse(qty.text);
        if (n == null || n <= 0) return;
        final next = add ? widget.current + n : widget.current - n;
        if (next < 0) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Stok sıfırın altına düşemez.'))); return; }
        await db.collection('products').doc(widget.id).update({'stock': next, 'updatedAt': FieldValue.serverTimestamp()});
        await db.collection('stock_movements').add({'productId': widget.id, 'productName': widget.name, 'quantity': n, 'type': add ? 'in' : 'out', 'createdAt': FieldValue.serverTimestamp(), 'userId': auth.currentUser!.uid});
        if (context.mounted) Navigator.pop(context);
      }, child: const Text('Uygula')),
    ],
  );
}

class UsersPage extends StatelessWidget {
  const UsersPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: FloatingActionButton.extended(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateUserPage())), icon: const Icon(Icons.person_add), label: const Text('Kullanıcı aç')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('users').snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 90), children: snap.data!.docs.map((doc) {
          final d = doc.data();
          return Card(child: ListTile(
            leading: CircleAvatar(child: Text((d['name'] ?? '?').toString().characters.first.toUpperCase())),
            title: Text(d['name'] ?? 'Kullanıcı'),
            subtitle: Text('${d['email'] ?? ''} • ${d['role'] == 'admin' ? 'Yetkili' : 'Personel'} • ${d['active'] == false ? 'Pasif' : 'Aktif'}'),
            trailing: IconButton(icon: const Icon(Icons.tune, color: accent), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditUserPage(id: doc.id, data: d)))),
          ));
        }).toList());
      },
    ),
  );
}

class CreateUserPage extends StatefulWidget {
  const CreateUserPage({super.key});
  @override
  State<CreateUserPage> createState() => _CreateUserPageState();
}
class _CreateUserPageState extends State<CreateUserPage> {
  final name = TextEditingController(), email = TextEditingController(), pass = TextEditingController();
  bool busy = false;
  Future<void> create() async {
    if (name.text.trim().isEmpty || email.text.trim().isEmpty || pass.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ad, e-posta ve en az 6 karakterli şifre girin.'))); return;
    }
    setState(() => busy = true);
    try {
      // İkincil hesap oluştururken mevcut yöneticinin oturumu kapanmasın diye
      // Firebase Auth kullanıcı oluşturma işlemi ayrı bir uygulama örneğinde yapılır.
      final secondary = await Firebase.initializeApp(name: 'secondary-auth', options: Firebase.app().options);
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondary);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(email: email.text.trim(), password: pass.text);
      await db.collection('users').doc(cred.user!.uid).set({
        'name': name.text.trim(), 'email': email.text.trim(), 'role': 'staff', 'active': true,
        'permissions': {'products': false, 'stock': false},
        'createdAt': FieldValue.serverTimestamp(),
      });
      await secondaryAuth.signOut(); await secondary.delete();
      if (mounted) Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(authMessage(e))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kullanıcı oluşturulamadı: $e')));
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Yeni kullanıcı')), body: ListView(padding: const EdgeInsets.all(16), children: [
    TextField(controller: name, decoration: const InputDecoration(labelText: 'Ad soyad')),
    const SizedBox(height: 12), TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'E-posta')),
    const SizedBox(height: 12), TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Geçici şifre (en az 6 karakter)')),
    const SizedBox(height: 20), FilledButton(onPressed: busy ? null : create, child: busy ? const CircularProgressIndicator() : const Text('PERSONEL OLUŞTUR')),
  ]));
}

class EditUserPage extends StatefulWidget {
  final String id; final Map<String, dynamic> data;
  const EditUserPage({super.key, required this.id, required this.data});
  @override
  State<EditUserPage> createState() => _EditUserPageState();
}
class _EditUserPageState extends State<EditUserPage> {
  late bool active, products, stock;
  @override
  void initState() {
    super.initState();
    active = widget.data['active'] != false;
    final p = widget.data['permissions'] as Map? ?? {};
    products = p['products'] == true; stock = p['stock'] == true;
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Kullanıcı yetkileri')), body: ListView(padding: const EdgeInsets.all(16), children: [
    Text(widget.data['name'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
    Text(widget.data['email'] ?? '', style: const TextStyle(color: muted)),
    const SizedBox(height: 20),
    SwitchListTile(value: active, onChanged: (v) => setState(() => active = v), title: const Text('Hesap aktif')),
    SwitchListTile(value: products, onChanged: (v) => setState(() => products = v), title: const Text('Ürünleri yönetme izni')),
    SwitchListTile(value: stock, onChanged: (v) => setState(() => stock = v), title: const Text('Stok yönetme izni')),
    const SizedBox(height: 20),
    FilledButton(onPressed: () async {
      await db.collection('users').doc(widget.id).update({'active': active, 'permissions': {'products': products, 'stock': stock}});
      if (context.mounted) Navigator.pop(context);
    }, child: const Text('YETKİLERİ KAYDET')),
  ]));
}
