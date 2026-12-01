import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:excel/excel.dart' as xls;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'firebase_options.dart';

const navy = Color(0xFF17243A);
const panel = Color(0xFFFFFFFF);
const accent = Color(0xFF087F8C);
const muted = Color(0xFF667085);
const pageBg = Color(0xFFF3F6FA);
final auth = FirebaseAuth.instance;
final db = FirebaseFirestore.instance;
const secureStorage = FlutterSecureStorage();
final ValueNotifier<bool> localLocked = ValueNotifier<bool>(false);

Future<void> saveOfflineCredential(String email, String password) async {
  final random = Random.secure();
  final salt = List<int>.generate(16, (_) => random.nextInt(256));
  final saltText = salt.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  final digest = sha256.convert('$saltText:$password'.codeUnits).toString();
  await secureStorage.write(key: 'offline_email', value: email.trim());
  await secureStorage.write(key: 'offline_salt', value: saltText);
  await secureStorage.write(key: 'offline_password_hash', value: digest);
}

Future<void> lockApp() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('local_app_locked', true);
  localLocked.value = true;
}
String activeBusinessId = '';
CollectionReference<Map<String, dynamic>> tenantCollection(String name) {
  if (activeBusinessId.isEmpty) throw StateError('İşletme oturumu bulunamadı.');
  return db.collection('businesses').doc(activeBusinessId).collection(name);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Android'de Firestore yerel kaliciligini acik tut: okunan veriler cihazda saklanir,
  // cevrimdisi yazmalar baglanti gelince otomatik gonderilir.
  db.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  final prefs = await SharedPreferences.getInstance();
  localLocked.value = prefs.getBool('local_app_locked') ?? false;
  runApp(const IsletmemApp());
}

class IsletmemApp extends StatelessWidget {
  const IsletmemApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'İşletmem', debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: pageBg,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.light, surface: Colors.white),
      primaryColor: accent,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white, foregroundColor: navy, elevation: 0,
        centerTitle: false, surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(color: navy, fontSize: 19, fontWeight: FontWeight.w800),
        iconTheme: IconThemeData(color: navy),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE3E8EF))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE3E8EF))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: accent, width: 1.5)),
        labelStyle: const TextStyle(color: muted), hintStyle: const TextStyle(color: Color(0xFF98A2B3)),
      ),
      cardTheme: CardThemeData(
        color: Colors.white, elevation: 1, shadowColor: const Color(0x140B1F33),
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE9EEF4))),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white, elevation: 8, indicatorColor: accent.withOpacity(.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(fontSize: 11, fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500, color: states.contains(WidgetState.selected) ? accent : muted)),
      ),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14))),
      useMaterial3: true,
    ),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.0)),
      child: child ?? const SizedBox.shrink(),
    ),
    home: const AuthGate());
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(stream: auth.authStateChanges(), builder: (context, s) {
    if (s.connectionState == ConnectionState.waiting) return const LoadingPage();
    if (s.data == null) return const LoginPage();
    return ValueListenableBuilder<bool>(
      valueListenable: localLocked,
      builder: (context, locked, _) => locked
          ? const LocalUnlockPage()
          : RoleGate(user: s.data!),
    );
  });
}
class LoadingPage extends StatelessWidget { const LoadingPage({super.key}); @override Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator())); }
class RoleGate extends StatelessWidget {
  final User user; const RoleGate({super.key, required this.user});
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(stream: db.collection('users').doc(user.uid).snapshots(), builder: (context,s) {
    if (s.connectionState == ConnectionState.waiting) return const LoadingPage();
    final d=s.data?.data();
    if (d == null) return Scaffold(appBar: AppBar(title: const Text('Hesap yetkilendirmesi')), body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.lock_outline,size:48,color:accent), const SizedBox(height:12), const Text('Hesabınız henüz bir yönetici tarafından yetkilendirilmedi.',textAlign:TextAlign.center), const SizedBox(height:18), FilledButton.tonal(onPressed:()=>auth.signOut(),child:const Text('Çıkış yap'))]))));
    if (d['active']==false) return Scaffold(body: Center(child: Column(mainAxisSize:MainAxisSize.min,children:[const Text('Hesabınız devre dışı.'),TextButton(onPressed:()=>auth.signOut(),child:const Text('Çıkış yap'))])));
    if (d['role']=='platform_admin') return const PlatformCenterPage();
    final bid=(d['businessId']??'').toString();
    if (bid.isEmpty) return Scaffold(body: Center(child: Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.business_outlined,size:48,color:accent),const SizedBox(height:12),const Text('Hesabınız bir işletmeye bağlanmamış. merkez yöneticinizle iletişime geçin.',textAlign:TextAlign.center),TextButton(onPressed:()=>auth.signOut(),child:const Text('Çıkış yap'))]))));
    activeBusinessId=bid;
    return StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(stream:db.collection('businesses').doc(bid).snapshots(),builder:(context,biz){if(biz.connectionState==ConnectionState.waiting)return const LoadingPage();if(!biz.hasData||!biz.data!.exists||biz.data!.data()?['active']==false)return Scaffold(body:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('Bu işletme şu anda aktif değil.'),TextButton(onPressed:()=>auth.signOut(),child:const Text('Çıkış yap'))])));return HomePage(user:user,profile:d,business:biz.data!.data()??{});});
  });
}

class LoginPage extends StatefulWidget { const LoginPage({super.key}); @override State<LoginPage> createState()=>_LoginPageState(); }
class _LoginPageState extends State<LoginPage> {
  final email=TextEditingController(), password=TextEditingController(); bool busy=false,hide=true; String? error;
  Future<void> login() async { if(email.text.trim().isEmpty||password.text.isEmpty)return; setState(() { busy=true; error=null; }); try { await auth.signInWithEmailAndPassword(email:email.text.trim(),password:password.text); await saveOfflineCredential(email.text.trim(), password.text); final prefs = await SharedPreferences.getInstance(); await prefs.setBool('local_app_locked', false); localLocked.value = false; } on FirebaseAuthException catch(e){error=authMessage(e);} catch(e){error='Giriş yapılamadı: $e';} if(mounted)setState(()=>busy=false); }
  @override Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:440),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Container(height:82,decoration:BoxDecoration(color:accent.withOpacity(.15),borderRadius:BorderRadius.circular(24)),child:const Icon(Icons.storefront_rounded,size:44,color:accent)),const SizedBox(height:24),const Text('İŞLETMEM',textAlign:TextAlign.center,style:TextStyle(fontSize:27,fontWeight:FontWeight.w900,letterSpacing:1.2)),const SizedBox(height:6),const Text('Satış • Stok • Cari • Raporlama',textAlign:TextAlign.center,style:TextStyle(color:muted)),const SizedBox(height:32),TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'E-posta',prefixIcon:Icon(Icons.person_outline))),const SizedBox(height:14),TextField(controller:password,obscureText:hide,onSubmitted:(_)=>login(),decoration:InputDecoration(labelText:'Şifre',prefixIcon:const Icon(Icons.lock_outline),suffixIcon:IconButton(onPressed:()=>setState(()=>hide=!hide),icon:Icon(hide?Icons.visibility:Icons.visibility_off)))),if(error!=null)Padding(padding:const EdgeInsets.only(top:12),child:Text(error!,style:const TextStyle(color:Colors.redAccent))),const SizedBox(height:22),FilledButton(onPressed:busy?null:login,style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(vertical:16)),child:busy?const CircularProgressIndicator():const Text('GİRİŞ YAP')),const SizedBox(height:14),const Text('Hesap oluşturma işlemi yönetici tarafından yapılır.',textAlign:TextAlign.center,style:TextStyle(color:muted,fontSize:12))]))))));
}
class LocalUnlockPage extends StatefulWidget {
  const LocalUnlockPage({super.key});
  @override
  State<LocalUnlockPage> createState() => _LocalUnlockPageState();
}

class _LocalUnlockPageState extends State<LocalUnlockPage> {
  final password = TextEditingController();
  bool busy = false;
  bool hide = true;
  String? error;

  Future<void> unlock() async {
    if (password.text.isEmpty || busy) return;
    setState(() { busy = true; error = null; });
    try {
      final salt = await secureStorage.read(key: 'offline_salt');
      final savedHash = await secureStorage.read(key: 'offline_password_hash');
      if (salt == null || savedHash == null) {
        throw Exception('Çevrimdışı giriş kaydı bulunamadı. İnternet bağlantısıyla giriş yapın.');
      }
      final enteredHash = sha256.convert('$salt:${password.text}'.codeUnits).toString();
      if (enteredHash != savedHash) {
        throw Exception('Şifre hatalı.');
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('local_app_locked', false);
      localLocked.value = false;
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  void dispose() { password.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(height: 82, decoration: BoxDecoration(color: accent.withOpacity(.15), borderRadius: BorderRadius.circular(24)), child: const Icon(Icons.lock_person_rounded, size: 44, color: accent)),
          const SizedBox(height: 24),
          const Text('İŞLETMEM KİLİTLİ', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('İnternet bağlantısı olmadan devam etmek için daha önce kullandığınız şifreyi girin.', textAlign: TextAlign.center, style: TextStyle(color: muted)),
          const SizedBox(height: 28),
          FutureBuilder<String?>(future: secureStorage.read(key: 'offline_email'), builder: (context, snapshot) => Text(snapshot.data ?? 'Kayıtlı kullanıcı', textAlign: TextAlign.center, style: const TextStyle(color: muted))),
          const SizedBox(height: 18),
          TextField(controller: password, obscureText: hide, onSubmitted: (_) => unlock(), decoration: InputDecoration(labelText: 'Şifre', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(onPressed: () => setState(() => hide = !hide), icon: Icon(hide ? Icons.visibility : Icons.visibility_off)))),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
          const SizedBox(height: 22),
          FilledButton(onPressed: busy ? null : unlock, style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)), child: busy ? const CircularProgressIndicator() : const Text('ÇEVRİMDIŞI DEVAM ET')),
          const SizedBox(height: 12),
          const Text('Not: Bu ekran Firebase oturumunu kapatmaz. İnternet geldiğinde bekleyen işlemler eşitlenebilir.', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11)),
        ])),
    ))),
  );
}

String authMessage(FirebaseAuthException e){switch(e.code){case'user-not-found':case'invalid-credential':case'wrong-password':return'E-posta veya şifre hatalı.';case'invalid-email':return'Geçerli bir e-posta girin.';case'email-already-in-use':return'Bu e-posta zaten kayıtlı.';case'too-many-requests':return'Çok fazla deneme yapıldı. Daha sonra tekrar deneyin.';default:return e.message??'Kimlik doğrulama hatası.';}}

class HomePage extends StatefulWidget { final User user; final Map<String,dynamic> profile; final Map<String,dynamic> business; const HomePage({super.key,required this.user,required this.profile,required this.business}); @override State<HomePage> createState()=>_HomePageState(); }

class _HomePageState extends State<HomePage>{
 int index=0;
 bool get admin=>widget.profile['role']=='admin';
 bool can(String k)=>admin||((widget.profile['permissions'] as Map?)?[k]==true);
 @override Widget build(BuildContext context){
  final pages=<Widget>[const DashboardPage(),const SearchPage()];
  final nav=<NavigationDestination>[
   const NavigationDestination(icon:Icon(Icons.dashboard_outlined),label:'Özet'),
   const NavigationDestination(icon:Icon(Icons.search),label:'Bul')];
  if(can('sales')){pages.add(const SalesPage());nav.add(const NavigationDestination(icon:Icon(Icons.point_of_sale),label:'Satış'));}
  if(can('products')){pages.add(const ProductsPage());nav.add(const NavigationDestination(icon:Icon(Icons.inventory_2_outlined),label:'Ürünler'));}
  if(can('stock')){pages.add(const StockPage());nav.add(const NavigationDestination(icon:Icon(Icons.warehouse_outlined),label:'Stok'));}
  pages.add(MorePage(admin:admin,canCustomers:can('customers'),canReports:can('reports'),canStock:can('stock'),canCash:can('cash'),canExpenses:can('expenses'),canAttendance:can('attendance')));
  nav.add(const NavigationDestination(icon:Icon(Icons.grid_view),label:'Diğer'));
  final selected=index.clamp(0,pages.length-1);
  return Scaffold(appBar:AppBar(title:Text((widget.business['businessName']??'İşletmem').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),actions:[Padding(padding:const EdgeInsets.only(right:8),child:Center(child:Text(widget.profile['name']??'Kullanıcı',style:const TextStyle(color:muted)))),IconButton(tooltip:'Kilitle',onPressed:lockApp,icon:const Icon(Icons.lock_outline)),IconButton(tooltip:'Çıkış yap / işletme değiştir',onPressed:()async{final ok=await confirm(context,'Hesaptan çıkış','Mevcut hesaptan çıkıp başka işletme hesabıyla giriş yapmak istiyor musunuz?');if(ok){localLocked.value=false;final prefs=await SharedPreferences.getInstance();await prefs.setBool('local_app_locked',false);await auth.signOut();}},icon:const Icon(Icons.logout))]),body:IndexedStack(index:selected,children:pages),bottomNavigationBar:NavigationBar(selectedIndex:selected,onDestinationSelected:(v)=>setState(()=>index=v),destinations:nav));
 }
}
class MorePage extends StatelessWidget{
 final bool admin,canCustomers,canReports,canStock,canCash,canExpenses,canAttendance;
 const MorePage({super.key,required this.admin,required this.canCustomers,required this.canReports,this.canStock=false,this.canCash=false,this.canExpenses=false,this.canAttendance=false});
 Widget item(BuildContext context,IconData icon,String title,String subtitle,Widget page)=>Card(child:ListTile(leading:Icon(icon,color:accent),title:Text(title),subtitle:Text(subtitle),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>page))));
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.fromLTRB(16,16,16,24),children:[
 const Text('İŞLETME YÖNETİMİ',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900)),
 if(canExpenses)item(context,Icons.account_balance_wallet_outlined,'Gelir – gider','Gelirleri, giderleri ve net sonucu takip et',const IncomeExpensePage()),
 if(canCash)item(context,Icons.point_of_sale,'Kasa yönetimi','Nakit ve kart kasa hareketleri',const CashPage()),
 if(canAttendance||admin)item(context,Icons.badge_outlined,'Personel devam takibi','Personel giriş ve çıkış kayıtları',const AttendancePage()),
 if(canCustomers)item(context,Icons.people_alt_outlined,'Cari hesaplar','Müşteriler, borçlar ve tahsilatlar',const CustomersPage()),
 if(canReports)item(context,Icons.analytics_outlined,'Raporlama merkezi','Satış, stok, gelir-gider raporları ve dışa aktarım',const ReportsPage()),
 if(admin)Card(child:ListTile(leading:const Icon(Icons.manage_accounts_outlined,color:accent),title:const Text('Personel ve yetkiler'),subtitle:const Text('Personel hesabı aç ve izinleri düzenle'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const UsersPage())))),
 item(context,Icons.account_circle_outlined,'Hesap ve güvenlik','E-posta ve şifreni değiştir',const AccountSettingsPage())
 ]);
}

class SearchPage extends StatefulWidget{const SearchPage({super.key});@override State<SearchPage> createState()=>_SearchPageState();}
class _SearchPageState extends State<SearchPage>{final search=TextEditingController();String term='';@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(16),child:Column(children:[Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF203B66),Color(0xFF172943)]),borderRadius:BorderRadius.circular(20)),child:const Row(children:[Icon(Icons.qr_code_scanner,size:38,color:accent),SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Ürün fiyatını hemen bul',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),SizedBox(height:4),Text('Barkod okut veya ürün adını yaz',style:TextStyle(color:muted,fontSize:12))]))])),const SizedBox(height:16),TextField(controller:search,onChanged:(v)=>setState(()=>term=v.trim()),decoration:InputDecoration(hintText:'Ürün adı veya barkod...',prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(onPressed:()async{final c=await scanBarcode(context);if(c!=null&&mounted){search.text=c;setState(()=>term=c);}},icon:const Icon(Icons.qr_code_scanner,color:accent)))),const SizedBox(height:12),Expanded(child:term.isEmpty?const Center(child:Text('Aramak için ürün adı veya barkod girin',style:TextStyle(color:muted))):StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('products').snapshots(),builder:(context,s){if(s.hasError)return Text('Arama hatası: ${s.error}');if(!s.hasData)return const Center(child:CircularProgressIndicator());final q=term.toLowerCase();final docs=s.data!.docs.where((d){final x=d.data();return (x['name']??'').toString().toLowerCase().contains(q)||(x['barcode']??'').toString().contains(q);}).toList();if(docs.isEmpty)return const Center(child:Text('Ürün bulunamadı.'));return ListView.separated(itemCount:docs.length,separatorBuilder:(_,__)=>const SizedBox(height:8),itemBuilder:(c,i)=>ProductTile(data:docs[i].data()));}))]));}
class ProductTile extends StatelessWidget{final Map<String,dynamic> data;const ProductTile({super.key,required this.data});@override Widget build(BuildContext context){final p=(data['price'] as num?)?.toDouble()??0;final d=(data['discountPrice'] as num?)?.toDouble();final has=d!=null&&d>0&&d<p;return Card(child:ListTile(leading:const CircleAvatar(backgroundColor:navy,child:Icon(Icons.inventory_2,color:accent)),title:Text(data['name']??'Ürün'),subtitle:Text('Barkod: ${data['barcode']??'-'} • Stok: ${data['stock']??0}'),trailing:Text('${(has?d:p).toStringAsFixed(2)} ₺',style:const TextStyle(color:Color(0xFF71D7A2),fontSize:17,fontWeight:FontWeight.bold))));}}

Future<String?> scanBarcode(BuildContext context)=>Navigator.push<String>(context,MaterialPageRoute(builder:(_)=>const ScannerPage()));
class ScannerPage extends StatefulWidget{const ScannerPage({super.key});@override State<ScannerPage> createState()=>_ScannerPageState();}
class _ScannerPageState extends State<ScannerPage>{bool done=false;@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Barkod okut')),body:Stack(children:[MobileScanner(onDetect:(c){if(done)return;final code=c.barcodes.isNotEmpty?c.barcodes.first.rawValue:null;if(code!=null&&code.isNotEmpty){done=true;SystemSound.play(SystemSoundType.click);HapticFeedback.mediumImpact();Navigator.pop(context,code);}}),Center(child:Container(width:280,height:180,decoration:BoxDecoration(border:Border.all(color:accent,width:3),borderRadius:BorderRadius.circular(18)))),const Positioned(bottom:48,left:20,right:20,child:Text('Barkodu çerçevenin içine hizalayın',textAlign:TextAlign.center,style:TextStyle(fontSize:16,fontWeight:FontWeight.bold,shadows:[Shadow(blurRadius:8,color:Colors.black)])))]));}

class ProductsPage extends StatelessWidget {
  const ProductsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductFormPage())),
      icon: const Icon(Icons.add), label: const Text('Ürün ekle')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: tenantCollection('products').orderBy('name').snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Hata: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        if (snap.data!.docs.isEmpty) return const Center(child: Text('Henüz ürün eklenmemiş.'));
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
          itemCount: snap.data!.docs.length,
          itemBuilder: (context, i) {
            final doc = snap.data!.docs[i];
            final data = doc.data();
            return Card(child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.inventory_2, color: accent)),
              title: Text(data['name'] ?? ''),
              subtitle: Text('${data['barcode'] ?? 'Barkodsuz'} • Stok: ${data['stock'] ?? 0}'),
              trailing: Text('${((data['price'] as num?) ?? 0).toStringAsFixed(2)} ₺'),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductFormPage(id: doc.id, initial: data))),
            ));
          },
        );
      },
    ),
  );
}
class ProductFormPage extends StatefulWidget{final String? id;final Map<String,dynamic>? initial;const ProductFormPage({super.key,this.id,this.initial});@override State<ProductFormPage> createState()=>_ProductFormPageState();}
class _ProductFormPageState extends State<ProductFormPage>{final name=TextEditingController(),barcode=TextEditingController(),category=TextEditingController(),price=TextEditingController(),costPrice=TextEditingController(),discount=TextEditingController(),stock=TextEditingController(),minStock=TextEditingController(),expiryDate=TextEditingController(),description=TextEditingController();bool busy=false;@override void initState(){super.initState();final d=widget.initial;if(d!=null){name.text=d['name']??'';barcode.text=d['barcode']??'';category.text=d['category']??'';price.text='${d['price']??''}';costPrice.text='${d['costPrice']??''}';discount.text='${d['discountPrice']??''}';stock.text='${d['stock']??0}';minStock.text='${d['minStock']??5}';final expiry=d['expiryDate'];if(expiry is Timestamp){final dt=expiry.toDate();expiryDate.text='${dt.year}-${dt.month.toString().padLeft(2,'0')}-${dt.day.toString().padLeft(2,'0')}';}description.text=d['description']??'';}}
List<String> tokens(String n,String b){final v=<String>{n.toLowerCase().trim(),b.trim()};for(final w in n.toLowerCase().split(RegExp(r'\s+'))){if(w.length>=2)v.add(w);}return v.where((e)=>e.isNotEmpty).toList();}
Future<void> save()async{final p=double.tryParse(price.text.replaceAll(',','.'));final q=int.tryParse(stock.text)??0;final minQty=int.tryParse(minStock.text)??5;final expiryRaw=expiryDate.text.trim();final expiryParsed=expiryRaw.isEmpty?null:DateTime.tryParse(expiryRaw);final dp=double.tryParse(discount.text.replaceAll(',','.'));if(name.text.trim().isEmpty||p==null||p<0||minQty<0||(expiryRaw.isNotEmpty&&expiryParsed==null)){showMsg(context,'Ürün adı, geçerli fiyat, minimum stok ve YYYY-AA-GG biçiminde son kullanma tarihi girin.');return;}setState(()=>busy=true);try{final n=name.text.trim(),b=barcode.text.trim();final data=<String,dynamic>{'name':n,'barcode':b,'category':category.text.trim(),'price':p,'costPrice':double.tryParse(costPrice.text.replaceAll(',','.'))??0,'discountPrice':dp,'stock':q,'minStock':minQty,'expiryDate':expiryParsed==null?null:Timestamp.fromDate(DateTime(expiryParsed.year,expiryParsed.month,expiryParsed.day)),'description':description.text.trim(),'searchTokens':tokens(n,b),'updatedAt':FieldValue.serverTimestamp(),'updatedBy':auth.currentUser!.uid};if(widget.id==null){data['createdAt']=FieldValue.serverTimestamp();await tenantCollection('products').add(data);}else{await tenantCollection('products').doc(widget.id).update(data);}if(mounted)Navigator.pop(context);}catch(e){showMsg(context,'Kaydedilemedi: $e');}finally{if(mounted)setState(()=>busy=false);}}
Future<void> delete()async{final ok=await confirm(context,'Ürün silinsin mi?','Bu işlem geri alınamaz.');if(ok){await tenantCollection('products').doc(widget.id).delete();if(mounted)Navigator.pop(context);}}
Future<void> scanBarcode() async {
  final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const ScannerPage()));
  if (code != null && code.isNotEmpty && mounted) {
    barcode.text = code;
    setState(() {});
    SystemSound.play(SystemSoundType.click);
    HapticFeedback.mediumImpact();
  }
}
Widget field(TextEditingController c,String l,{TextInputType type=TextInputType.text})=>Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:c,keyboardType:type,decoration:InputDecoration(labelText:l)));
@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.id==null?'Yeni ürün':'Ürünü düzenle'),actions:[if(widget.id!=null)IconButton(onPressed:delete,icon:const Icon(Icons.delete_outline,color:Colors.redAccent))]),body:ListView(padding:const EdgeInsets.all(16),children:[Container(height:74,decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(16)),child:const Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.inventory_2_outlined,color:accent),SizedBox(width:10),Text('Fotoğrafsız ürün kartı') ])),const SizedBox(height:18),field(name,'Ürün adı *'),
Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:barcode,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'Barkod',hintText:'Barkodu okut veya elle yaz',suffixIcon:IconButton(tooltip:'Kamerayla barkod okut',onPressed:busy?null:scanBarcode,icon:const Icon(Icons.qr_code_scanner,color:accent))))),
field(category,'Kategori'),Row(children:[Expanded(child:field(price,'Satış fiyatı (₺) *',type:const TextInputType.numberWithOptions(decimal:true))),const SizedBox(width:10),Expanded(child:field(costPrice,'Alış fiyatı (₺)',type:const TextInputType.numberWithOptions(decimal:true)))]),field(discount,'İndirimli fiyat (₺)',type:const TextInputType.numberWithOptions(decimal:true)),field(stock,'Stok miktarı',type:TextInputType.number),field(minStock,'Kritik stok seviyesi',type:TextInputType.number),Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:expiryDate,keyboardType:TextInputType.datetime,decoration:const InputDecoration(labelText:'Son kullanma tarihi (YYYY-AA-GG)',hintText:'Örn. 2027-05-30'))),field(description,'Açıklama / not'),const SizedBox(height:8),FilledButton(onPressed:busy?null:save,child:busy?const CircularProgressIndicator():const Text('KAYDET'))]));}

class StockPage extends StatelessWidget {
  const StockPage({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: tenantCollection('products').orderBy('name').snapshots(),
    builder: (context, snap) {
      if (snap.hasError) return Center(child: Text('${snap.error}'));
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      return ListView(
        padding: const EdgeInsets.all(12),
        children: snap.data!.docs.map((doc) {
          final data = doc.data();
          return Card(child: ListTile(
            title: Text(data['name'] ?? ''),
            subtitle: Text('Mevcut stok: ${data['stock'] ?? 0} • Kritik seviye: ${data['minStock'] ?? 5}${data['expiryDate'] != null ? ' • SKT: ${dateText(data['expiryDate'])}' : ''}'),
            trailing: IconButton(
              icon: const Icon(Icons.add_box_outlined, color: accent),
              onPressed: () => showDialog(context: context, builder: (_) => StockDialog(
                id: doc.id, name: data['name'] ?? '', current: (data['stock'] as num?)?.toInt() ?? 0)),
            ),
          ));
        }).toList(),
      );
    },
  );
}
class StockDialog extends StatefulWidget{final String id,name;final int current;const StockDialog({super.key,required this.id,required this.name,required this.current});@override State<StockDialog> createState()=>_StockDialogState();}
class _StockDialogState extends State<StockDialog> {
  final qty = TextEditingController();
  bool add = true;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('${widget.name} • Stok işlemi'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('Mevcut stok: ${widget.current}'),
      const SizedBox(height: 12),
      SegmentedButton<bool>(
        segments: const [ButtonSegment(value: true, label: Text('Stok ekle')), ButtonSegment(value: false, label: Text('Stok düş'))],
        selected: {add}, onSelectionChanged: (v) => setState(() => add = v.first)),
      const SizedBox(height: 12),
      TextField(controller: qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Miktar')),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
      FilledButton(onPressed: () async {
        final n = int.tryParse(qty.text);
        if (n == null || n <= 0) return;
        try {
          final ref = tenantCollection('products').doc(widget.id);
          // Stok belgesi daha once cihazda gorulmus olmali; cache'den oku.
          final snap = await ref.get(const GetOptions(source: Source.cache));
          if (!snap.exists) throw Exception('Bu ürün cihazda kayıtlı değil. İnternete bağlanıp ürünleri bir kez eşitleyin.');
          final cur = (snap.data()?['stock'] as num?)?.toInt() ?? 0;
          final next = add ? cur + n : cur - n;
          if (next < 0) throw Exception('Stok sıfırın altına düşemez.');
          final batch = db.batch();
          batch.update(ref, {'stock': next, 'updatedAt': FieldValue.serverTimestamp()});
          final movement = tenantCollection('stock_movements').doc();
          batch.set(movement, {'productId': widget.id, 'productName': widget.name, 'quantity': n, 'type': add ? 'in' : 'out', 'createdAt': FieldValue.serverTimestamp(), 'userId': auth.currentUser!.uid});
          await batch.commit();
          if (context.mounted) Navigator.pop(context);
        } catch (e) { showMsg(context, 'Stok işlemi yapılamadı: $e'); }
      }, child: const Text('Uygula')),
    ],
  );
}
class SalesPage extends StatefulWidget{const SalesPage({super.key});@override State<SalesPage> createState()=>_SalesPageState();}
class _SalesPageState extends State<SalesPage>{final search=TextEditingController();final Map<String,CartLine> cart={};String term='';String payment='Nakit';String? customerId;String? customerName;bool busy=false;double get total=>cart.values.fold(0,(a,b)=>a+b.price*b.qty);
void addProduct(QueryDocumentSnapshot<Map<String,dynamic>> doc){final d=doc.data();setState((){if(cart.containsKey(doc.id)){cart[doc.id]!.qty++;}else{cart[doc.id]=CartLine(id:doc.id,name:d['name']??'',barcode:d['barcode']??'',price:((d['discountPrice'] as num?)?.toDouble()??0)>0&&((d['discountPrice'] as num).toDouble())<((d['price'] as num?)?.toDouble()??0)?(d['discountPrice'] as num).toDouble():(d['price'] as num?)?.toDouble()??0,stock:(d['stock'] as num?)?.toInt()??0,costPrice:(d['costPrice'] as num?)?.toDouble()??0,qty:1);}});SystemSound.play(SystemSoundType.click);HapticFeedback.mediumImpact();}
Future<void> checkout()async{if(cart.isEmpty||busy)return;if(payment=='Veresiye'&&customerId==null){showMsg(context,'Veresiye satış için müşteri seçin.');return;}for(final l in cart.values){if(l.qty>l.stock){showMsg(context,'${l.name} için yeterli stok yok. Mevcut: ${l.stock}');return;}}setState(()=>busy=true);try{final saleRef=tenantCollection('sales').doc();final lines=cart.values.map((l)=>{'productId':l.id,'name':l.name,'barcode':l.barcode,'price':l.price,'costPrice':l.costPrice,'quantity':l.qty,'lineTotal':l.price*l.qty,'lineProfit':(l.price-l.costPrice)*l.qty}).toList();final batch=db.batch();for(final l in cart.values){final ref=tenantCollection('products').doc(l.id);final snap=await ref.get(const GetOptions(source:Source.cache));if(!snap.exists)throw Exception('${l.name} cihazda kayıtlı değil. Önce internetle ürünleri eşitleyin.');final current=(snap.data()?['stock'] as num?)?.toInt()??0;if(current<l.qty)throw Exception('${l.name} stokta yeterli değil.');batch.update(ref,{'stock':current-l.qty,'updatedAt':FieldValue.serverTimestamp()});final movement=tenantCollection('stock_movements').doc();batch.set(movement,{'productId':l.id,'productName':l.name,'quantity':l.qty,'type':'sale','createdAt':FieldValue.serverTimestamp(),'userId':auth.currentUser!.uid,'saleId':saleRef.id});}double customerBalance=0;if(payment=='Veresiye'){final cr=tenantCollection('customers').doc(customerId!);final customerSnap=await cr.get(const GetOptions(source:Source.cache));if(!customerSnap.exists)throw Exception('Müşteri cihazda kayıtlı değil. Önce internetle müşteri listesini eşitleyin.');customerBalance=(customerSnap.data()?['balance'] as num?)?.toDouble()??0;batch.update(cr,{'balance':customerBalance+total,'updatedAt':FieldValue.serverTimestamp()});final tr=tenantCollection('customer_transactions').doc();batch.set(tr,{'customerId':customerId,'customerName':customerName,'type':'sale','amount':total,'saleId':saleRef.id,'items':lines,'description':'Veresiye satış','createdAt':FieldValue.serverTimestamp(),'userId':auth.currentUser!.uid});}batch.set(saleRef,{'items':lines,'total':total,'paymentType':payment,'customerId':payment=='Veresiye'?customerId:null,'customerName':payment=='Veresiye'?customerName:null,'createdAt':FieldValue.serverTimestamp(),'userId':auth.currentUser!.uid,'userEmail':auth.currentUser!.email});await batch.commit();if(mounted){setState(() { cart.clear(); customerId=null; customerName=null; term=''; search.clear(); });showMsg(context,'Satış kaydedildi. İnternet yoksa bağlantı gelince otomatik senkronize edilecek.');}}catch(e){showMsg(context,'Satış tamamlanamadı: $e');}finally{if(mounted)setState(()=>busy=false);}}
Future<void> chooseCustomer()async{final c=await showModalBottomSheet<Map<String,String>>(context:context,isScrollControlled:true,builder:(_)=>const CustomerPicker());if(c!=null)setState(() { customerId=c['id']; customerName=c['name']; });}
@override Widget build(BuildContext context)=>Column(children:[Padding(padding:const EdgeInsets.fromLTRB(12,12,12,6),child:Row(children:[Expanded(child:TextField(controller:search,onChanged:(v)=>setState(()=>term=v.trim().toLowerCase()),decoration:const InputDecoration(hintText:'Ürün adı veya barkod',prefixIcon:Icon(Icons.search)))),const SizedBox(width:8),IconButton.filled(onPressed:()async{final c=await scanBarcode(context);if(c!=null&&mounted){final found=await tenantCollection('products').where('barcode',isEqualTo:c).limit(1).get(const GetOptions(source:Source.cache));if(found.docs.isNotEmpty){addProduct(found.docs.first);search.clear();setState(()=>term='');}else{search.text=c;setState(()=>term=c.toLowerCase());showMsg(context,'Bu barkodla kayıtlı ürün bulunamadı.');}}},icon:const Icon(Icons.qr_code_scanner))])),if(term.isNotEmpty)SizedBox(height:150,child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('products').snapshots(),builder:(c,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());final docs=s.data!.docs.where((d){final x=d.data();return (x['name']??'').toString().toLowerCase().contains(term)||(x['barcode']??'').toString().contains(term);}).toList();return ListView(children:docs.map((d)=>ListTile(title:Text(d.data()['name']??''),subtitle:Text('Stok ${d.data()['stock']??0}'),trailing:Text('${d.data()['price']??0} ₺'),onTap:(){addProduct(d);search.clear();setState(()=>term='');})).toList());})),Expanded(child:cart.isEmpty?const Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.shopping_cart_outlined,size:58,color:muted),SizedBox(height:8),Text('Satış için barkod okutun veya ürün arayın',style:TextStyle(color:muted))])):ListView(padding:const EdgeInsets.symmetric(horizontal:12),children:cart.values.map((l)=>Card(child:ListTile(title:Text(l.name),subtitle:Text('${l.price.toStringAsFixed(2)} ₺ × ${l.qty}'),trailing:Row(mainAxisSize:MainAxisSize.min,children:[IconButton(onPressed:()=>setState(()=>l.qty=max(1,l.qty-1)),icon:const Icon(Icons.remove_circle_outline)),Text('${l.qty}'),IconButton(onPressed:()=>setState(()=>l.qty++),icon:const Icon(Icons.add_circle_outline)),IconButton(onPressed:()=>setState(()=>cart.remove(l.id)),icon:const Icon(Icons.delete_outline,color:Colors.redAccent))])))).toList())),Container(padding:const EdgeInsets.fromLTRB(14,10,14,14),decoration:const BoxDecoration(color:panel,borderRadius:BorderRadius.vertical(top:Radius.circular(20))),child:Column(children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('TOPLAM',style:TextStyle(color:muted,fontWeight:FontWeight.bold)),Text('${total.toStringAsFixed(2)} ₺',style:const TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:Color(0xFF71D7A2)))]),const SizedBox(height:8),if(payment=='Veresiye')Row(children:[Expanded(child:Text(customerName??'Müşteri seçilmedi',maxLines:1,overflow:TextOverflow.ellipsis)),TextButton(onPressed:chooseCustomer,child:const Text('Müşteri seç'))]),Row(children:['Nakit','Kart','Veresiye'].map((p)=>Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:ChoiceChip(label:Center(child:Text(p)),selected:payment==p,onSelected:(_)=>setState(()=>payment=p),showCheckmark:false)))).toList()),const SizedBox(height:8),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:busy||cart.isEmpty?null:checkout,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.check_circle_outline),label:Text(busy?'İşleniyor...':'SATIŞI TAMAMLA'),style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(vertical:15))))]))]);}
class CartLine{final String id,name,barcode;final double price,costPrice;final int stock;int qty;CartLine({required this.id,required this.name,required this.barcode,required this.price,required this.costPrice,required this.stock,required this.qty});}

class CustomerPicker extends StatefulWidget{const CustomerPicker({super.key});@override State<CustomerPicker> createState()=>_CustomerPickerState();}
class _CustomerPickerState extends State<CustomerPicker>{
 Future<void> addCustomer()async{
  final name=TextEditingController(),phone=TextEditingController(),address=TextEditingController();
  final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Yeni cari ekle'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:name,decoration:const InputDecoration(labelText:'Müşteri adı / unvan *')),TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Telefon')),TextField(controller:address,decoration:const InputDecoration(labelText:'Adres'))])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('İptal')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Kaydet'))]));
  if(ok==true&&name.text.trim().isNotEmpty){final ref=await tenantCollection('customers').add({'name':name.text.trim(),'phone':phone.text.trim(),'address':address.text.trim(),'balance':0.0,'createdAt':FieldValue.serverTimestamp()});if(mounted)Navigator.pop(context,<String,String>{'id':ref.id,'name':name.text.trim()});}
 }
 @override Widget build(BuildContext context)=>SafeArea(child:SizedBox(height:MediaQuery.of(context).size.height*.78,child:Column(children:[Padding(padding:const EdgeInsets.all(12),child:Row(children:[const Expanded(child:Text('Veresiye müşterisi seç',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),),FilledButton.icon(onPressed:addCustomer,icon:const Icon(Icons.person_add),label:const Text('Yeni cari'))])),Expanded(child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('customers').orderBy('name').snapshots(),builder:(c,s){if(s.hasError)return Center(child:Text('Cari listesi alınamadı: ${s.error}'));if(!s.hasData)return const Center(child:CircularProgressIndicator());return ListView(children:s.data!.docs.map((d){final x=d.data();return ListTile(leading:const Icon(Icons.person_outline),title:Text(x['name']??''),subtitle:Text(x['phone']??''),trailing:Text('${((x['balance'] as num?)??0).toStringAsFixed(2)} ₺'),onTap:()=>Navigator.pop(context,<String,String>{'id':d.id,'name':(x['name']??'').toString()}));}).toList());}))])));}


class CustomersPage extends StatelessWidget {
  const CustomersPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomerFormPage())),
      icon: const Icon(Icons.person_add), label: const Text('Cari ekle')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: tenantCollection('customers').orderBy('name').snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Hata: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        if (snap.data!.docs.isEmpty) return const Center(child: Text('Henüz cari hesap yok.'));
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
          children: snap.data!.docs.map((doc) {
            final data = doc.data();
            final balance = (data['balance'] as num?)?.toDouble() ?? 0;
            return Card(child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(data['name'] ?? ''),
              subtitle: Text(data['phone'] ?? ''),
              trailing: Text('${balance.toStringAsFixed(2)} ₺', style: TextStyle(fontWeight: FontWeight.bold, color: balance > 0 ? Colors.orangeAccent : Colors.greenAccent)),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerDetailPage(id: doc.id, data: data))),
            ));
          }).toList(),
        );
      },
    ),
  );
}
class CustomerFormPage extends StatefulWidget{const CustomerFormPage({super.key});@override State<CustomerFormPage> createState()=>_CustomerFormPageState();}
class _CustomerFormPageState extends State<CustomerFormPage> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final note = TextEditingController();
  bool busy = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Yeni cari hesap')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Müşteri adı *')),
      const SizedBox(height: 12),
      TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Telefon')),
      const SizedBox(height: 12),
      TextField(controller: note, decoration: const InputDecoration(labelText: 'Not')),
      const SizedBox(height: 20),
      FilledButton(onPressed: busy ? null : () async {
        if (name.text.trim().isEmpty) { showMsg(context, 'Müşteri adı zorunludur.'); return; }
        setState(() => busy = true);
        try {
          await tenantCollection('customers').add({'name': name.text.trim(), 'phone': phone.text.trim(), 'note': note.text.trim(), 'balance': 0.0, 'createdAt': FieldValue.serverTimestamp(), 'createdBy': auth.currentUser!.uid});
          if (context.mounted) Navigator.pop(context);
        } catch (e) { showMsg(context, 'Cari oluşturulamadı: $e'); }
        finally { if (mounted) setState(() => busy = false); }
      }, child: const Text('CARİYİ KAYDET')),
    ]),
  );
}
class CustomerDetailPage extends StatelessWidget{final String id;final Map<String,dynamic> data;const CustomerDetailPage({super.key,required this.id,required this.data});@override Widget build(BuildContext context){final bal=(data['balance'] as num?)?.toDouble()??0;return Scaffold(appBar:AppBar(title:Text(data['name']??'Cari hesap'),actions:[IconButton(tooltip:'Hesap ekstresi PDF paylaş',onPressed:()=>exportCustomerPdf(id,data),icon:const Icon(Icons.picture_as_pdf))]),body:Column(children:[Container(width:double.infinity,margin:const EdgeInsets.all(12),padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(18)),child:Column(children:[Text(data['name']??'',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),Text(data['phone']??'',style:const TextStyle(color:muted)),const SizedBox(height:8),const Text('GÜNCEL BORÇ',style:TextStyle(color:muted)),Text('${bal.toStringAsFixed(2)} ₺',style:TextStyle(fontSize:30,fontWeight:FontWeight.w900,color:bal>0?Colors.orangeAccent:Colors.greenAccent)),const SizedBox(height:10),FilledButton.icon(onPressed:()=>showPaymentDialog(context,id,data['name']??''),icon:const Icon(Icons.payments),label:const Text('ÖDEME AL'))])),const Padding(padding:EdgeInsets.all(12),child:Align(alignment:Alignment.centerLeft,child:Text('Hesap hareketleri',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)))),Expanded(child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('customer_transactions').where('customerId',isEqualTo:id).snapshots(),builder:(c,s){if(s.hasError)return Center(child:Text('Hareketler yüklenemedi: ${s.error}'));if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.docs.isEmpty)return const Center(child:Text('Hareket bulunmuyor.'));final movements=[...s.data!.docs]..sort((a,b){final at=a.data()['createdAt'];final bt=b.data()['createdAt'];if(at is Timestamp&&bt is Timestamp)return bt.compareTo(at);return 0;});return ListView(children:movements.map((d){final x=d.data(),isPayment=x['type']=='payment';final amount=(x['amount'] as num?)?.toDouble()??0;return ListTile(leading:Icon(isPayment?Icons.call_received:Icons.shopping_bag_outlined,color:isPayment?Colors.greenAccent:Colors.orangeAccent),title:Text(isPayment?'Ödeme alındı':'Veresiye satış'),subtitle:Text('${dateText(x['createdAt'])} • ${x['description']??''}'),trailing:Text('${isPayment?'-':'+'}${amount.toStringAsFixed(2)} ₺',style:TextStyle(color:isPayment?Colors.greenAccent:Colors.orangeAccent,fontWeight:FontWeight.bold)));}).toList());}))]));}}
Future<void> showPaymentDialog(BuildContext context,String id,String name)async{final c=TextEditingController();final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text('$name • Ödeme al'),content:TextField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Alınan tutar (₺)')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('İptal')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Kaydet'))]));if(ok!=true)return;final amount=double.tryParse(c.text.replaceAll(',','.'));if(amount==null||amount<=0){showMsg(context,'Geçerli ödeme tutarı girin.');return;}try{final ref=tenantCollection('customers').doc(id);final snap=await ref.get(const GetOptions(source:Source.cache));if(!snap.exists)throw Exception('Müşteri cihazda kayıtlı değil.');final old=(snap.data()?['balance'] as num?)?.toDouble()??0;if(amount>old)throw Exception('Ödeme mevcut borçtan fazla olamaz.');final batch=db.batch();batch.update(ref,{'balance':old-amount,'updatedAt':FieldValue.serverTimestamp()});final tr=tenantCollection('customer_transactions').doc();batch.set(tr,{'customerId':id,'customerName':name,'type':'payment','amount':amount,'description':'Cari ödeme','createdAt':FieldValue.serverTimestamp(),'userId':auth.currentUser!.uid});await batch.commit();showMsg(context,'Ödeme kaydedildi. İnternet yoksa bağlantı gelince otomatik senkronize edilecek.');}catch(e){showMsg(context,'Ödeme kaydedilemedi: $e');}}

class AccountSettingsPage extends StatefulWidget {
  const AccountSettingsPage({super.key});
  @override State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}
class _AccountSettingsPageState extends State<AccountSettingsPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final currentPassword = TextEditingController();
  final newPassword = TextEditingController();
  bool busy=false, hideCurrent=true, hideNew=true;
  @override void initState(){super.initState(); email.text=auth.currentUser?.email??''; _loadName();}
  Future<void> _loadName() async { final u=auth.currentUser; if(u==null)return; try { final d=await db.collection('users').doc(u.uid).get(); if(mounted) name.text=(d.data()?['name']??'').toString(); } catch (_) {} }
  @override void dispose(){name.dispose();email.dispose();currentPassword.dispose();newPassword.dispose();super.dispose();}
  Future<void> save() async {
    final user=auth.currentUser; if(user==null)return;
    if(currentPassword.text.isEmpty){showMsg(context,'Güvenlik için mevcut şifrenizi girin.');return;}
    if(newPassword.text.isNotEmpty && newPassword.text.length<6){showMsg(context,'Yeni şifre en az 6 karakter olmalı.');return;}
    if(email.text.trim().isEmpty || !email.text.contains('@')){showMsg(context,'Geçerli bir e-posta adresi girin.');return;}
    setState(()=>busy=true);
    try {
      final credential=EmailAuthProvider.credential(email:user.email!,password:currentPassword.text);
      await user.reauthenticateWithCredential(credential);
      final newEmail=email.text.trim();
      if(newEmail!=user.email){await user.updateEmail(newEmail);}
      if(newPassword.text.isNotEmpty){await user.updatePassword(newPassword.text);}
      final updates=<String,dynamic>{};
      if(newEmail!=user.email) updates['email']=newEmail;
      if(name.text.trim().isNotEmpty) updates['name']=name.text.trim();
      if(updates.isNotEmpty) await db.collection('users').doc(user.uid).update(updates);
      if(mounted) showMsg(context,newEmail!=user.email?'Doğrulama bağlantısı yeni e-posta adresinize gönderildi.':'Hesap bilgileriniz güncellendi.');
      currentPassword.clear();newPassword.clear();
    } on FirebaseAuthException catch(e){if(mounted)showMsg(context,authMessage(e));}
      catch(e){if(mounted)showMsg(context,'Hesap güncellenemedi: $e');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Hesap ve güvenlik')),body:ListView(padding:const EdgeInsets.all(16),children:[const Text('Giriş bilgileri',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),const SizedBox(height:12),TextField(controller:name,decoration:const InputDecoration(labelText:'Ad soyad (isteğe bağlı)')),const SizedBox(height:10),TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Yeni e-posta adresi')),const SizedBox(height:20),const Text('Şifre değişikliği',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),const SizedBox(height:10),TextField(controller:currentPassword,obscureText:hideCurrent,decoration:InputDecoration(labelText:'Mevcut şifre',suffixIcon:IconButton(onPressed:()=>setState(()=>hideCurrent=!hideCurrent),icon:Icon(hideCurrent?Icons.visibility:Icons.visibility_off)))),const SizedBox(height:10),TextField(controller:newPassword,obscureText:hideNew,decoration:InputDecoration(labelText:'Yeni şifre (değiştirmek istemiyorsanız boş bırakın)',suffixIcon:IconButton(onPressed:()=>setState(()=>hideNew=!hideNew),icon:Icon(hideNew?Icons.visibility:Icons.visibility_off)))),const SizedBox(height:20),FilledButton.icon(onPressed:busy?null:save,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.save),label:const Text('DEĞİŞİKLİKLERİ KAYDET'))]));
}

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  String period = 'Bugün';
  DateTime get start {
    final n = DateTime.now();
    if (period == 'Bugün') return DateTime(n.year, n.month, n.day);
    if (period == 'Son 7 gün') return DateTime(n.year, n.month, n.day).subtract(const Duration(days: 6));
    if (period == 'Bu ay') return DateTime(n.year, n.month, 1);
    if (period == 'Geçen ay') return DateTime(n.year, n.month - 1, 1);
    return DateTime(2000);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: (period == 'Tüm zamanlar'
      ? tenantCollection('sales').orderBy('createdAt', descending: true)
      : (period == 'Geçen ay'
        ? tenantCollection('sales').where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start)).where('createdAt', isLessThan: Timestamp.fromDate(DateTime(DateTime.now().year, DateTime.now().month, 1))).orderBy('createdAt', descending: true)
        : tenantCollection('sales').where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start)).orderBy('createdAt', descending: true))).snapshots(),
    builder: (context, snap) {
      if (snap.hasError) return Center(child: Text('Rapor hatası: ${snap.error}'));
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      final sales = snap.data!.docs.where((doc) {
        final created = doc.data()['createdAt'];
        if (period == 'Tüm zamanlar') return true;
        if (created is! Timestamp) return false;
        final dt = created.toDate();
        if (period == 'Geçen ay') { final n=DateTime.now(); return !dt.isBefore(start) && dt.isBefore(DateTime(n.year,n.month,1)); }
        return !dt.isBefore(start);
      }).toList();
      double revenue = 0, cash = 0, card = 0, credit = 0, profit = 0;
      final Map<String, int> units = {};
      for (final doc in sales) {
        final data = doc.data();
        final amount = (data['total'] as num?)?.toDouble() ?? 0;
        revenue += amount;
        if (data['paymentType'] == 'Nakit') cash += amount;
        if (data['paymentType'] == 'Kart') card += amount;
        if (data['paymentType'] == 'Veresiye') credit += amount;
        for (final item in (data['items'] as List? ?? [])) {
          if (item is Map) {
            final name = (item['name'] ?? 'Ürün').toString();
            final quantity = (item['quantity'] as num?)?.toInt() ?? 0;
            units[name] = (units[name] ?? 0) + quantity;
            profit += (item['lineProfit'] as num?)?.toDouble() ?? 0;
          }
        }
      }
      final marginPercent = revenue > 0 ? (profit / revenue) * 100 : 0.0;
      final top = units.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      return ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text('RAPORLAMA MERKEZİ', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: period,
            decoration: const InputDecoration(labelText: 'Rapor dönemi'),
            items: ['Bugün', 'Son 7 gün', 'Bu ay', 'Geçen ay', 'Tüm zamanlar'].map((x) => DropdownMenuItem(value: x, child: Text(x))).toList(),
            onChanged: (v) => setState(() => period = v ?? 'Bugün'),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.65, crossAxisSpacing: 8, mainAxisSpacing: 8,
            children: [
              MetricCard('Toplam ciro', revenue, '₺', Icons.trending_up),
              MetricCard('Satış işlemi', sales.length.toDouble(), ' adet', Icons.receipt_long),
              MetricCard('Nakit', cash, '₺', Icons.payments),
              MetricCard('Kart', card, '₺', Icons.credit_card),
              MetricCard('Veresiye', credit, '₺', Icons.account_balance_wallet),
              MetricCard('Brüt kâr', profit, '₺', Icons.insights),
              MetricCard('Kâr marjı', marginPercent, '%', Icons.percent),
            ],
          ),
          const SizedBox(height: 18),
          sectionTitle('En çok satılan ürünler'),
          if (top.isEmpty) const Text('Bu dönemde satış bulunmuyor.', style: TextStyle(color: muted)),
          ...top.take(10).map((e) => ListTile(dense: true, title: Text(e.key), trailing: Text('${e.value} adet', style: const TextStyle(fontWeight: FontWeight.bold)))),
          const SizedBox(height: 12),
          sectionTitle('Stok durumu'),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: tenantCollection('products').snapshots(),
            builder: (context, products) {
              if (products.hasError) return Text('Stok raporu alınamadı: ${products.error}');
              if (!products.hasData) return const LinearProgressIndicator();
              final docs = products.data!.docs;
              final low = docs.where((d) => ((d.data()['stock'] as num?)?.toInt() ?? 0) <= 5).toList();
              final total = docs.fold<int>(0, (sum, d) => sum + ((d.data()['stock'] as num?)?.toInt() ?? 0));
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Toplam ürün: ${docs.length} • Toplam stok: $total adet'),
                Text('Kritik stok (5 veya altı): ${low.length} ürün', style: TextStyle(color: low.isEmpty ? Colors.greenAccent : Colors.orangeAccent)),
                ...low.take(8).map((d) => ListTile(dense: true, title: Text(d.data()['name'] ?? ''), trailing: Text('${d.data()['stock'] ?? 0} adet', style: const TextStyle(color: Colors.orangeAccent)))),
              ]);
            },
          ),
          const SizedBox(height: 14),
          sectionTitle('Cari borçları'),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: tenantCollection('customers').orderBy('balance', descending: true).limit(100).snapshots(),
            builder: (context, customers) {
              if (customers.hasError) return Text('Cari raporu alınamadı: ${customers.error}');
              if (!customers.hasData) return const LinearProgressIndicator();
              final debt = customers.data!.docs.where((d) => ((d.data()['balance'] as num?)?.toDouble() ?? 0) > 0).toList();
              final sum = debt.fold<double>(0, (a, d) => a + ((d.data()['balance'] as num?)?.toDouble() ?? 0));
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Toplam açık cari borç: ${sum.toStringAsFixed(2)} ₺', style: const TextStyle(fontWeight: FontWeight.bold)),
                ...debt.take(8).map((d) => ListTile(dense: true, title: Text(d.data()['name'] ?? ''), trailing: Text('${((d.data()['balance'] as num?) ?? 0).toStringAsFixed(2)} ₺'))),
              ]);
            },
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => exportReportPdf(period, sales, revenue, cash, card, credit, profit, top),
            icon: const Icon(Icons.picture_as_pdf), label: const Text('BU RAPORU PDF OLARAK PAYLAŞ'),
          ),
          const SizedBox(height:8),
          OutlinedButton.icon(
            onPressed: () => exportSalesExcel(period, sales),
            icon: const Icon(Icons.table_view), label: const Text('SATIŞLARI EXCEL OLARAK PAYLAŞ'),
          ),
          const SizedBox(height:8),
          FilledButton.tonalIcon(
            onPressed: () => exportOperationalPdf(period, sales),
            icon: const Icon(Icons.picture_as_pdf_outlined), label: const Text('STOK, ALIŞ VE CARİ RAPORLARINI PDF AKTAR'),
          ),
          const SizedBox(height:8),
          OutlinedButton.icon(
            onPressed: () => exportOperationalExcel(period, sales),
            icon: const Icon(Icons.table_chart_outlined), label: const Text('TÜM RAPORLARI EXCEL AKTAR'),
          ),
        ],
      );
    },
  );
}

class MetricCard extends StatelessWidget {
 final String label, suffix; final double value; final IconData icon;
 const MetricCard(this.label, this.value, this.suffix, this.icon, {super.key});
 @override Widget build(BuildContext context) => Card(
  child: Padding(padding: const EdgeInsets.all(15), child: Column(
   crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween,
   children: [
    Container(width: 36, height: 36, decoration: BoxDecoration(color: accent.withOpacity(.10), borderRadius: BorderRadius.circular(11)), child: Icon(icon, color: accent, size: 20)),
    const SizedBox(height: 10), Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600)),
    const SizedBox(height: 5), Text('${value.toStringAsFixed(2)}$suffix', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w900)),
   ],
  )),
 );
}
Widget sectionTitle(String s)=>Padding(padding:const EdgeInsets.only(bottom:6),child:Text(s,style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold)));

String latin(String s)=>s.replaceAll('ç','c').replaceAll('Ç','C').replaceAll('ğ','g').replaceAll('Ğ','G').replaceAll('ı','i').replaceAll('İ','I').replaceAll('ö','o').replaceAll('Ö','O').replaceAll('ş','s').replaceAll('Ş','S').replaceAll('ü','u').replaceAll('Ü','U');
Future<void> sharePdf(String filename,pw.Document pdf)async{final bytes=await pdf.save();await Share.shareXFiles([XFile.fromData(bytes,mimeType:'application/pdf',name:filename)],text:'İşletmem raporu');}
Future<void> exportReportPdf(String period,List<QueryDocumentSnapshot<Map<String,dynamic>>> sales,double revenue,double cash,double card,double credit,double profit,List<MapEntry<String,int>> top)async{final pdf=pw.Document();pdf.addPage(pw.MultiPage(pageFormat:PdfPageFormat.a4,build:(c)=>[pw.Header(level:0,child:pw.Text('ISLETMEM - $period RAPORU')),pw.Paragraph(text:'Rapor tarihi: ${DateTime.now().toString().substring(0,16)}'),pw.Table.fromTextArray(data:[['Gosterge','Tutar'],['Toplam ciro','${revenue.toStringAsFixed(2)} TL'],['Satis adedi','${sales.length}'],['Nakit','${cash.toStringAsFixed(2)} TL'],['Kart','${card.toStringAsFixed(2)} TL'],['Veresiye','${credit.toStringAsFixed(2)} TL'],['Brut kar','${profit.toStringAsFixed(2)} TL']]),pw.SizedBox(height:18),pw.Text('En cok satilan urunler',style:pw.TextStyle(fontSize:15,fontWeight:pw.FontWeight.bold)),pw.Table.fromTextArray(data:[['Urun','Adet'],...top.take(30).map((e)=>[latin(e.key),'${e.value}'])]),pw.SizedBox(height:16),pw.Text('Bu rapor İşletmem mobil uygulamasindan olusturulmustur.') ]));await sharePdf('APM_Rapor_${DateTime.now().millisecondsSinceEpoch}.pdf',pdf);}
Future<void> exportCustomerPdf(String id,Map<String,dynamic> customer)async{final snap=await tenantCollection('customer_transactions').where('customerId',isEqualTo:id).get();final pdf=pw.Document();final rows=<List<String>>[['Tarih','Islem','Aciklama','Tutar']];final transactions=[...snap.docs]..sort((a,b){final at=a.data()['createdAt'];final bt=b.data()['createdAt'];if(at is Timestamp&&bt is Timestamp)return at.compareTo(bt);return 0;});for(final d in transactions){final x=d.data(),payment=x['type']=='payment';final itemText=payment?'':((x['items'] as List? ??[]).map((it)=>'${it['name']} x${it['quantity']}').join(', '));rows.add([dateText(x['createdAt']),payment?'Odeme':'Veresiye satis',latin(itemText.isEmpty?(x['description']??'').toString():itemText),'${payment?'-':'+'}${((x['amount'] as num?)??0).toStringAsFixed(2)} TL']);}final balance=(customer['balance'] as num?)?.toDouble()??0;pdf.addPage(pw.MultiPage(pageFormat:PdfPageFormat.a4,build:(c)=>[pw.Header(level:0,child:pw.Text('CARI HESAP EKSTRESI')),pw.Text('Musteri: ${latin(customer['name']??'')}'),pw.Text('Telefon: ${customer['phone']??'-'}'),pw.SizedBox(height:8),pw.Text('Guncel borc: ${balance.toStringAsFixed(2)} TL',style:pw.TextStyle(fontSize:16,fontWeight:pw.FontWeight.bold)),pw.SizedBox(height:16),pw.Table.fromTextArray(data:rows),pw.SizedBox(height:16),pw.Text('İşletmem') ]));await sharePdf('Cari_Ekstre_${DateTime.now().millisecondsSinceEpoch}.pdf',pdf);}



// Yeni modüller, mevcut businesses/{businessId} tenant yapısının alt koleksiyonlarını kullanır.

Future<void> exportOperationalPdf(String period,List<QueryDocumentSnapshot<Map<String,dynamic>>> sales)async{
 final products=await tenantCollection('products').get();final purchases=await tenantCollection('purchases').orderBy('createdAt',descending:true).limit(500).get();final customers=await tenantCollection('customers').get();
 final pdf=pw.Document();final stockRows=products.docs.map((d){final x=d.data();return [latin((x['name']??'').toString()),'${x['stock']??0}','${x['costPrice']??0}','${x['price']??0}'];}).toList();
 final purchaseRows=purchases.docs.map((d){final x=d.data();return [latin((x['productName']??'').toString()),latin((x['supplier']??'').toString()),'${x['quantity']??0}','${x['costPrice']??0}','${x['lineTotal']??0}'];}).toList();
 final debtRows=customers.docs.where((d)=>((d.data()['balance'] as num?)??0)>0).map((d){final x=d.data();return [latin((x['name']??'').toString()),'${x['phone']??''}','${x['balance']??0}'];}).toList();
 pdf.addPage(pw.MultiPage(pageFormat:PdfPageFormat.a4,build:(c)=>[
  pw.Header(level:0,child:pw.Text('ISLETMEM - $period RAPORLARI')),
  pw.Paragraph(text:'Satis adedi: ${sales.length}'),
  pw.Header(level:1,child:pw.Text('Stok ve maliyet raporu')),
  pw.Table.fromTextArray(headers:['Urun','Stok','Alis fiyati','Satis fiyati'],data:stockRows),
  pw.Header(level:1,child:pw.Text('Alis fisleri')),
  pw.Table.fromTextArray(headers:['Urun','Tedarikci','Miktar','Birim alis','Toplam'],data:purchaseRows),
  pw.Header(level:1,child:pw.Text('Acik cari hesaplar')),
  pw.Table.fromTextArray(headers:['Musteri','Telefon','Bakiye'],data:debtRows),
 ]));
 await sharePdf('Isletmem_Tum_Raporlar.pdf',pdf);
}
Future<void> exportOperationalExcel(String period,List<QueryDocumentSnapshot<Map<String,dynamic>>> sales)async{
 final products=await tenantCollection('products').get();final purchases=await tenantCollection('purchases').get();final customers=await tenantCollection('customers').get();
 final book=xls.Excel.createExcel();final sh=book['Stok'];sh.appendRow([xls.TextCellValue('Ürün'),xls.TextCellValue('Barkod'),xls.TextCellValue('Stok'),xls.TextCellValue('Alış fiyatı'),xls.TextCellValue('Satış fiyatı')]);
 for(final d in products.docs){final x=d.data();sh.appendRow([xls.TextCellValue('${x['name']??''}'),xls.TextCellValue('${x['barcode']??''}'),xls.DoubleCellValue(((x['stock'] as num?)??0).toDouble()),xls.DoubleCellValue(((x['costPrice'] as num?)??0).toDouble()),xls.DoubleCellValue(((x['price'] as num?)??0).toDouble())]);}
 final buy=book['Alışlar'];buy.appendRow([xls.TextCellValue('Tarih'),xls.TextCellValue('Tedarikçi'),xls.TextCellValue('Fatura'),xls.TextCellValue('Ürün'),xls.TextCellValue('Miktar'),xls.TextCellValue('Alış fiyatı'),xls.TextCellValue('Toplam')]);
 for(final d in purchases.docs){final x=d.data();buy.appendRow([xls.TextCellValue(dateText(x['createdAt'])),xls.TextCellValue('${x['supplier']??''}'),xls.TextCellValue('${x['invoiceNo']??''}'),xls.TextCellValue('${x['productName']??''}'),xls.DoubleCellValue(((x['quantity'] as num?)??0).toDouble()),xls.DoubleCellValue(((x['costPrice'] as num?)??0).toDouble()),xls.DoubleCellValue(((x['lineTotal'] as num?)??0).toDouble())]);}
 final cust=book['Cariler'];cust.appendRow([xls.TextCellValue('Müşteri'),xls.TextCellValue('Telefon'),xls.TextCellValue('Bakiye')]);
 for(final d in customers.docs){final x=d.data();cust.appendRow([xls.TextCellValue('${x['name']??''}'),xls.TextCellValue('${x['phone']??''}'),xls.DoubleCellValue(((x['balance'] as num?)??0).toDouble())]);}
 final bytes=book.encode();if(bytes==null)return;await Share.shareXFiles([XFile.fromData(Uint8List.fromList(bytes),mimeType:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',name:'Isletmem_Tum_Raporlar.xlsx')],text:'İşletmem $period tüm raporlar');
}

class DashboardPage extends StatelessWidget{
 const DashboardPage({super.key});
 @override Widget build(BuildContext context)=>StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
  stream:tenantCollection('sales').snapshots(),
  builder:(context,salesSnap){
   if(salesSnap.hasError)return Center(child:Text('Özet yüklenemedi: ${salesSnap.error}'));
   if(!salesSnap.hasData)return const Center(child:CircularProgressIndicator());
   final now=DateTime.now();final today=salesSnap.data!.docs.where((d){final t=d.data()['createdAt'];return t is Timestamp&&t.toDate().year==now.year&&t.toDate().month==now.month&&t.toDate().day==now.day;}).toList();
   final revenue=today.fold<double>(0,(s,d)=>s+((d.data()['total'] as num?)?.toDouble()??0));
   final profit=today.fold<double>(0,(s,d){double p=0;for(final it in (d.data()['items'] as List? ??[])){if(it is Map)p+=(it['lineProfit'] as num?)?.toDouble()??0;}return s+p;});
   return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('products').snapshots(),builder:(context,productsSnap){
    if(!productsSnap.hasData)return const Padding(padding:EdgeInsets.all(20),child:LinearProgressIndicator());
    final products=productsSnap.data!.docs;final low=products.where((d){final x=d.data();final min=(x['minStock'] as num?)?.toInt()??5;return ((x['stock'] as num?)?.toInt()??0)<=min;}).toList();
    return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('cash_transactions').snapshots(),builder:(context,cashSnap){
     double income=0,expense=0;
     for(final d in cashSnap.data?.docs??[]){final x=d.data();final t=x['createdAt'];if(t is Timestamp&&t.toDate().year==now.year&&t.toDate().month==now.month){final amount=(x['amount'] as num?)?.toDouble()??0;if(x['type']=='income')income+=amount;if(x['type']=='expense')expense+=amount;}}
     return ListView(padding:const EdgeInsets.all(14),children:[
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF087F8C),Color(0xFF145A70)]),borderRadius:BorderRadius.circular(20)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('BUGÜNÜN ÖZETİ',style:TextStyle(color:Colors.white70,fontSize:12,fontWeight:FontWeight.bold,letterSpacing:.8)),const SizedBox(height:8),Text('₺${revenue.toStringAsFixed(2)}',style:const TextStyle(fontSize:32,fontWeight:FontWeight.w900,color:Colors.white,letterSpacing:-.5)),Text('${today.length} satış işlemi',style:const TextStyle(color:Colors.white70))])),
      const SizedBox(height:12),
      GridView.count(crossAxisCount:2,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisSpacing:8,mainAxisSpacing:8,childAspectRatio:1.55,children:[
       MetricCard('Bugünkü brüt kâr',profit,' ₺',Icons.trending_up),
       MetricCard('Ürün çeşidi',products.length.toDouble(),' adet',Icons.inventory_2),
       MetricCard('Bu ay gelir',income,' ₺',Icons.south_west),
       MetricCard('Bu ay gider',expense,' ₺',Icons.north_east),
      ]),
      const SizedBox(height:14),sectionTitle('Kritik stok uyarıları'),
      if(low.isEmpty)const ListTile(leading:Icon(Icons.check_circle,color:Colors.green),title:Text('Kritik stokta ürün yok')),
      ...low.take(8).map((d){final x=d.data();return ListTile(dense:true,leading:const Icon(Icons.warning_amber,color:Colors.orange),title:Text(x['name']??'Ürün'),subtitle:Text('Minimum: ${x['minStock']??5}'),trailing:Text('${x['stock']??0} adet'));}),
      const SizedBox(height:12),sectionTitle('Son satışlar'),
      ...today.take(5).map((d){final x=d.data();return ListTile(dense:true,leading:const Icon(Icons.receipt_long,color:accent),title:Text('${(x['total'] as num?)?.toStringAsFixed(2)??'0.00'} ₺'),subtitle:Text('${x['paymentType']??'-'} • ${dateText(x['createdAt'])}'));})
     ]);
    });
   });
  });
}

class IncomeExpensePage extends StatelessWidget{
 const IncomeExpensePage({super.key});
 Future<void> add(BuildContext context,String type)async{
  final title=TextEditingController(),amount=TextEditingController(),note=TextEditingController();String category=type=='income'?'Diğer gelir':'Genel gider';
  final ok=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,set)=>AlertDialog(title:Text(type=='income'?'Gelir ekle':'Gider ekle'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
   TextField(controller:title,decoration:const InputDecoration(labelText:'Açıklama *')),
   const SizedBox(height:8),TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Tutar (₺) *')),
   const SizedBox(height:8),DropdownButtonFormField<String>(value:category,decoration:const InputDecoration(labelText:'Kategori'),items:(type=='income'?['Diğer gelir','Satış dışı gelir','Tahsilat']:['Genel gider','Kira','Elektrik-su','Personel','Alış / tedarik','Ulaşım','Vergi']).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>set(()=>category=v??category)),
   const SizedBox(height:8),TextField(controller:note,decoration:const InputDecoration(labelText:'Not (isteğe bağlı)'))
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('İptal')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Kaydet'))])));
  if(ok==true){final value=double.tryParse(amount.text.replaceAll(',','.'));if(title.text.trim().isEmpty||value==null||value<=0){showMsg(context,'Açıklama ve geçerli tutar girin.');return;}await tenantCollection('cash_transactions').add({'type':type,'title':title.text.trim(),'category':category,'note':note.text.trim(),'amount':value,'method':'Nakit','createdAt':FieldValue.serverTimestamp(),'userId':auth.currentUser!.uid});}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Gelir – gider')),body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('cash_transactions').orderBy('createdAt',descending:true).limit(200).snapshots(),builder:(context,s){if(s.hasError)return Center(child:Text('Hata: ${s.error}'));if(!s.hasData)return const Center(child:CircularProgressIndicator());double inc=0,exp=0;for(final d in s.data!.docs){final x=d.data(),v=(x['amount'] as num?)?.toDouble()??0;if(x['type']=='income')inc+=v;else exp+=v;}return Column(children:[
  Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:MetricCard('Gelir',inc,' ₺',Icons.south_west)),Expanded(child:MetricCard('Gider',exp,' ₺',Icons.north_east)),Expanded(child:MetricCard('Net',inc-exp,' ₺',Icons.account_balance))])),
  Row(children:[Expanded(child:Padding(padding:const EdgeInsets.all(6),child:FilledButton.icon(onPressed:()=>add(context,'income'),icon:const Icon(Icons.add),label:const Text('Gelir ekle')))),Expanded(child:Padding(padding:const EdgeInsets.all(6),child:OutlinedButton.icon(onPressed:()=>add(context,'expense'),icon:const Icon(Icons.remove),label:const Text('Gider ekle'))))]),
  Expanded(child:ListView(children:s.data!.docs.map((d){final x=d.data(),isIn=x['type']=='income';return ListTile(leading:Icon(isIn?Icons.arrow_downward:Icons.arrow_upward,color:isIn?Colors.greenAccent:Colors.orangeAccent),title:Text(x['title']??''),subtitle:Text('${x['category']??''} • ${dateText(x['createdAt'])}'),trailing:Text('${isIn?'+':'-'}${((x['amount'] as num?)??0).toStringAsFixed(2)} ₺',style:TextStyle(color:isIn?Colors.greenAccent:Colors.orangeAccent,fontWeight:FontWeight.bold)));}).toList()))
 ]);}));
}

class CashPage extends StatelessWidget{
 const CashPage({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Kasa yönetimi')),body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('cash_transactions').orderBy('createdAt',descending:true).limit(300).snapshots(),builder:(context,s){if(s.hasError)return Center(child:Text('Kasa yüklenemedi: ${s.error}'));if(!s.hasData)return const Center(child:CircularProgressIndicator());double cash=0,card=0;for(final d in s.data!.docs){final x=d.data();final a=(x['amount'] as num?)?.toDouble()??0;final sign=x['type']=='expense'?-1:1;if((x['method']??'Nakit')=='Kart')card+=a*sign;else cash+=a*sign;}return ListView(padding:const EdgeInsets.all(12),children:[
 GridView.count(crossAxisCount:2,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),children:[MetricCard('Nakit kasa net',cash,' ₺',Icons.payments),MetricCard('Kart net',card,' ₺',Icons.credit_card)]),
 sectionTitle('Son kasa hareketleri'),...s.data!.docs.map((d){final x=d.data(),income=x['type']=='income';return Card(child:ListTile(leading:Icon(income?Icons.add_circle:Icons.remove_circle,color:income?Colors.green:Colors.orange),title:Text(x['title']??(income?'Gelir':'Gider')),subtitle:Text('${x['method']??'Nakit'} • ${dateText(x['createdAt'])}'),trailing:Text('${income?'+':'-'}${((x['amount'] as num?)??0).toStringAsFixed(2)} ₺')));})
 ]);}));
}

class AttendancePage extends StatelessWidget{
 const AttendancePage({super.key});
 String get today{final n=DateTime.now();return '${n.year}${n.month.toString().padLeft(2,'0')}${n.day.toString().padLeft(2,'0')}';}
 Future<void> toggle(BuildContext context,Map<String,dynamic> profile)async{
  final uid=auth.currentUser!.uid;final ref=tenantCollection('attendance').doc('${uid}_$today');final snap=await ref.get();final x=snap.data();
  if(x==null||x['checkOutAt']!=null){await ref.set({'userId':uid,'name':profile['name']??'Personel','dateKey':today,'checkInAt':FieldValue.serverTimestamp(),'checkOutAt':null,'createdAt':FieldValue.serverTimestamp()});showMsg(context,'Mesai başlangıcı kaydedildi.');}
  else{await ref.update({'checkOutAt':FieldValue.serverTimestamp()});showMsg(context,'Mesai bitişi kaydedildi.');}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Personel devam takibi')),body:StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(stream:tenantCollection('attendance').doc('${auth.currentUser!.uid}_$today').snapshots(),builder:(context,mine)=>StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('attendance').orderBy('createdAt',descending:true).limit(100).snapshots(),builder:(context,s){if(s.hasError)return Center(child:Text('Kayıtlar yüklenemedi: ${s.error}'));if(!s.hasData)return const Center(child:CircularProgressIndicator());final me=mine.data?.data();final working=me!=null&&me['checkOutAt']==null;return ListView(padding:const EdgeInsets.all(14),children:[
 Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(children:[Text(working?'Mesainiz devam ediyor':'Mesai kaydınız bulunmuyor',style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold)),const SizedBox(height:12),FilledButton.icon(onPressed:()=>toggle(context,{'name':auth.currentUser?.displayName??'Personel'}),icon:Icon(working?Icons.logout:Icons.login),label:Text(working?'ÇIKIŞ YAP':'İŞE GİRİŞ YAP'))]))),
 sectionTitle('Son personel kayıtları'),...s.data!.docs.map((d){final x=d.data();return ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text(x['name']??'Personel'),subtitle:Text('Giriş: ${dateText(x['checkInAt'])}\nÇıkış: ${dateText(x['checkOutAt'])}'),isThreeLine:true);})
 ]);})));
 }
}

Future<void> exportSalesExcel(String period,List<QueryDocumentSnapshot<Map<String,dynamic>>> sales)async{
 final book=xls.Excel.createExcel();final sheet=book['Satışlar'];sheet.appendRow([xls.TextCellValue('Tarih'),xls.TextCellValue('Ödeme'),xls.TextCellValue('Toplam (TL)'),xls.TextCellValue('Ürünler')]);
 for(final d in sales){final x=d.data();final items=(x['items'] as List? ??[]).map((it)=>it is Map?'${it['name']} x${it['quantity']}':'').join(', ');sheet.appendRow([xls.TextCellValue(dateText(x['createdAt'])),xls.TextCellValue((x['paymentType']??'').toString()),xls.DoubleCellValue(((x['total'] as num?)??0).toDouble()),xls.TextCellValue(items)]);}
 final bytes=book.encode();if(bytes==null)return;await Share.shareXFiles([XFile.fromData(Uint8List.fromList(bytes),mimeType:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',name:'Isletmem_Satis_Raporu.xlsx')],text:'İşletmem $period satış raporu');
}


class PurchasePage extends StatefulWidget{const PurchasePage({super.key});@override State<PurchasePage> createState()=>_PurchasePageState();}
class _PurchasePageState extends State<PurchasePage>{
 final supplier=TextEditingController(),invoiceNo=TextEditingController(),note=TextEditingController();
 final qty=TextEditingController(text:'1'),cost=TextEditingController(),sale=TextEditingController();
 String? productId;String productName='';bool busy=false;
 Future<void> savePurchase(List<QueryDocumentSnapshot<Map<String,dynamic>>> products)async{
  final q=double.tryParse(qty.text.replaceAll(',','.'));final c=double.tryParse(cost.text.replaceAll(',','.'));final p=double.tryParse(sale.text.replaceAll(',','.'));
  if(supplier.text.trim().isEmpty||productId==null||q==null||q<=0||c==null||c<0||p==null||p<0){showMsg(context,'Tedarikçi, ürün, miktar, alış ve satış fiyatını kontrol edin.');return;}
  setState(()=>busy=true);
  try{
   final product=products.firstWhere((d)=>d.id==productId);final old=product.data();final ref=tenantCollection('products').doc(productId);
   final batch=db.batch();
   batch.update(ref,{'stock':((old['stock'] as num?)?.toDouble()??0)+q,'costPrice':c,'price':p,'updatedAt':FieldValue.serverTimestamp()});
   final purchase=tenantCollection('purchases').doc();
   batch.set(purchase,{'supplier':supplier.text.trim(),'invoiceNo':invoiceNo.text.trim(),'productId':productId,'productName':productName,'quantity':q,'costPrice':c,'salePrice':p,'lineTotal':q*c,'note':note.text.trim(),'createdAt':FieldValue.serverTimestamp(),'createdBy':auth.currentUser?.uid});
   batch.set(tenantCollection('stock_movements').doc(),{'type':'purchase','productId':productId,'productName':productName,'quantity':q,'unitCost':c,'note':'Alış ${invoiceNo.text.trim()}','createdAt':FieldValue.serverTimestamp()});
   await batch.commit();if(mounted){showMsg(context,'Alış fişi kaydedildi, stok ve maliyet güncellendi.');supplier.clear();invoiceNo.clear();qty.text='1';cost.clear();sale.clear();note.clear();setState(()=>productId=null);}
  }catch(e){showMsg(context,'Alış kaydedilemedi: $e');}finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Alış fişi / faturası')),body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('products').orderBy('name').snapshots(),builder:(context,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());final products=s.data!.docs;return ListView(padding:const EdgeInsets.all(16),children:[
  const Text('TEDARİKÇİ VE FATURA',style:TextStyle(fontWeight:FontWeight.bold,color:accent)),const SizedBox(height:10),
  TextField(controller:supplier,decoration:const InputDecoration(labelText:'Toptancı / tedarikçi adı *')),
  const SizedBox(height:10),TextField(controller:invoiceNo,decoration:const InputDecoration(labelText:'Fatura / fiş numarası')),
  const SizedBox(height:18),const Text('ÜRÜN VE FİYAT BİLGİSİ',style:TextStyle(fontWeight:FontWeight.bold,color:accent)),
  const SizedBox(height:10),DropdownButtonFormField<String>(value:productId,decoration:const InputDecoration(labelText:'Ürün seç *'),items:products.map((d)=>DropdownMenuItem(value:d.id,child:Text(d.data()['name']??'Ürün',overflow:TextOverflow.ellipsis))).toList(),onChanged:(v){setState(()=>productId=v);final d=products.where((x)=>x.id==v);if(d.isNotEmpty){productName=d.first.data()['name']??'';cost.text='${d.first.data()['costPrice']??''}';sale.text='${d.first.data()['price']??''}';}}),
  const SizedBox(height:10),TextField(controller:qty,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Alınan miktar *')),
  const SizedBox(height:10),TextField(controller:cost,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Birim alış fiyatı (₺) *')),
  const SizedBox(height:10),TextField(controller:sale,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Güncel satış fiyatı (₺) *')),
  const SizedBox(height:10),TextField(controller:note,decoration:const InputDecoration(labelText:'Açıklama')),
  const SizedBox(height:18),FilledButton.icon(onPressed:busy?null:()=>savePurchase(products),icon:const Icon(Icons.save),label:Text(busy?'Kaydediliyor...':'ALIŞ FİŞİNİ KAYDET')),
  const SizedBox(height:22),const Text('SON ALIŞLAR',style:TextStyle(fontWeight:FontWeight.bold,color:accent)),
  StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:tenantCollection('purchases').orderBy('createdAt',descending:true).limit(30).snapshots(),builder:(c,p){if(!p.hasData)return const LinearProgressIndicator();return Column(children:p.data!.docs.map((d){final x=d.data();return Card(child:ListTile(title:Text(x['productName']??''),subtitle:Text('${x['supplier']??''} • ${x['quantity']??0} adet • Alış: ${x['costPrice']??0} ₺'),trailing:Text('${((x['lineTotal'] as num?)??0).toStringAsFixed(2)} ₺')));}).toList());})
 ]);}));
 }
}

class StockCountPage extends StatefulWidget{const StockCountPage({super.key});@override State<StockCountPage> createState()=>_StockCountPageState();}
class _StockCountPageState extends State<StockCountPage>{
 final Map<String,TextEditingController> counts={};bool busy=false;
 @override void dispose(){for(final c in counts.values){c.dispose();}super.dispose();}
 Future<void> saveCounts(List<QueryDocumentSnapshot<Map<String,dynamic>>> docs)async{
  setState(()=>busy=true);try{final batch=db.batch();int changed=0;
   for(final d in docs){final c=counts[d.id];if(c==null||c.text.trim().isEmpty)continue;final actual=double.tryParse(c.text.replaceAll(',','.'));if(actual==null||actual<0)continue;final old=(d.data()['stock'] as num?)?.toDouble()??0;if(actual==old)continue;
    batch.update(tenantCollection('products').doc(d.id),{'stock':actual,'updatedAt':FieldValue.serverTimestamp()});
    batch.set(tenantCollection('stock_movements').doc(),{'type':'count_adjustment','productId':d.id,'productName':d.data()['name']??'','previousStock':old,'quantity':actual-old,'countedStock':actual,'createdAt':FieldValue.serverTimestamp()});changed++;
   }
   if(changed>0)await batch.commit();if(mounted)showMsg(context,'Sayım tamamlandı. $changed ürünün stoğu güncellendi.');
  }catch(e){showMsg(context,'Sayım kaydedilemedi: $e');}finally{if(mounted)setState(()=>busy=false);}
 }
 @override
 Widget build(BuildContext context) => Scaffold(
  appBar: AppBar(title: const Text('Stok sayımı')),
  body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
   stream: tenantCollection('products').orderBy('name').snapshots(),
   builder: (context, snapshot) {
    if (!snapshot.hasData) {
     return const Center(child: CircularProgressIndicator());
    }
    final docs = snapshot.data!.docs;
    return Column(
     children: [
      const Padding(
       padding: EdgeInsets.all(12),
       child: Text(
        'Raf ve depodaki gerçek miktarı girin. Boş bırakılan ürünler değişmeden kalır.',
        style: TextStyle(color: muted),
       ),
      ),
      Expanded(
       child: ListView.builder(
        itemCount: docs.length,
        itemBuilder: (context, index) {
         final doc = docs[index];
         final data = doc.data();
         final controller = counts.putIfAbsent(
          doc.id,
          () => TextEditingController(text: '${data['stock'] ?? 0}'),
         );
         return Card(
          child: ListTile(
           title: Text(data['name'] ?? ''),
           subtitle: Text('Sistem stoğu: ${data['stock'] ?? 0}'),
           trailing: SizedBox(
            width: 105,
            child: TextField(
             controller: controller,
             keyboardType: const TextInputType.numberWithOptions(decimal: true),
             decoration: const InputDecoration(labelText: 'Sayım', isDense: true),
            ),
           ),
          ),
         );
        },
       ),
      ),
      Padding(
       padding: const EdgeInsets.all(12),
       child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
         onPressed: busy ? null : () => saveCounts(docs),
         icon: const Icon(Icons.fact_check),
         label: Text(busy ? 'Kaydediliyor...' : 'SAYIMI KAYDET'),
        ),
       ),
      ),
     ],
    );
   },
  ),
 );
 }
}

class PlatformCenterPage extends StatelessWidget {
  const PlatformCenterPage({super.key});
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('İŞLETMEM MERKEZ YÖNETİMİ'),actions:[IconButton(onPressed:()=>auth.signOut(),icon:const Icon(Icons.logout),tooltip:'Çıkış yap')]),
    floatingActionButton:FloatingActionButton.extended(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const CreateBusinessPage())),icon:const Icon(Icons.add_business),label:const Text('İşletme oluştur')),
    body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:db.collection('businesses').orderBy('createdAt',descending:true).snapshots(),builder:(context,s){if(s.hasError)return Center(child:Text('Hata: ${s.error}'));if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.docs.isEmpty)return const Center(child:Text('Henüz işletme oluşturulmadı.'));return ListView(padding:const EdgeInsets.all(14),children:s.data!.docs.map((d){final x=d.data();return Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.storefront)),title:Text((x['businessName']??'İşletme').toString()),subtitle:Text('${x['managerEmail']??''}\nVergi Dairesi: ${x['taxOffice']??'-'} • Vergi No: ${x['taxNumber']??'-'}\nDurum: ${x['active']==false?'Pasif':'Aktif'}'),isThreeLine:true,trailing:Switch(value:x['active']!=false,onChanged:(v)=>d.reference.update({'active':v,'updatedAt':FieldValue.serverTimestamp()}))));}).toList());})
  );
}

class CreateBusinessPage extends StatefulWidget {const CreateBusinessPage({super.key});@override State<CreateBusinessPage> createState()=>_CreateBusinessPageState();}
class _CreateBusinessPageState extends State<CreateBusinessPage>{
 final business=TextEditingController(),owner=TextEditingController(),email=TextEditingController(),phone=TextEditingController(),taxOffice=TextEditingController(),taxNumber=TextEditingController(),address=TextEditingController(),password=TextEditingController();bool busy=false,hide=true;
 Future<void> create()async{
  if(business.text.trim().isEmpty||owner.text.trim().isEmpty||email.text.trim().isEmpty||password.text.length<6){showMsg(context,'İşletme adı, yetkili adı, e-posta ve en az 6 karakterli şifre zorunludur.');return;}
  setState(()=>busy=true);FirebaseApp? secondary;String? createdUid;
  try{
   final existing = await db.collection('businesses').get();
   final used = existing.docs.map((d) => (d.data()['businessCode'] ?? '').toString()).where((v) => v.startsWith('KAPI-')).toList();
   final numbers = used.map((v) => int.tryParse(v.substring(5)) ?? 0).toList();
   numbers.sort();
   final nextNumber = (numbers.isEmpty ? 0 : numbers.last) + 1;
   final businessCode = 'KAPI-${nextNumber.toString().padLeft(3, '0')}';
   final bid = businessCode;
   final businessData={'businessId':bid,'businessCode':businessCode,'businessName':business.text.trim(),'ownerName':owner.text.trim(),'managerEmail':email.text.trim(),'phone':phone.text.trim(),'taxOffice':taxOffice.text.trim(),'taxNumber':taxNumber.text.trim(),'address':address.text.trim(),'active':true,'createdAt':FieldValue.serverTimestamp(),'createdBy':auth.currentUser!.uid};
   secondary=await Firebase.initializeApp(name:'business-auth-${DateTime.now().millisecondsSinceEpoch}',options:Firebase.app().options);
   final secondaryAuth=FirebaseAuth.instanceFor(app:secondary);
   final cred=await secondaryAuth.createUserWithEmailAndPassword(email:email.text.trim(),password:password.text);createdUid=cred.user!.uid;
   final batch=db.batch();
   batch.set(db.collection('businesses').doc(bid),businessData);
   batch.set(db.collection('users').doc(createdUid),{'name':owner.text.trim(),'email':email.text.trim(),'role':'admin','businessId':bid,'active':true,'permissions':{'products':true,'stock':true,'sales':true,'customers':true,'reports':true,'cash':true,'expenses':true,'attendance':true},'createdAt':FieldValue.serverTimestamp(),'createdBy':auth.currentUser!.uid});
   await batch.commit();
   await secondaryAuth.signOut();await secondary.delete();
   if(mounted){await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('İşletme oluşturuldu'),content:SelectableText('İşletme: ${business.text.trim()}\nİşletme kodu: $businessCode\nYönetici e-postası: ${email.text.trim()}\nGeçici şifre: ${password.text}\nİşletme kodu: $businessCode\n\nGiriş bilgilerini müşteriye güvenli şekilde iletin.'),actions:[FilledButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Tamam'))]));if(mounted)Navigator.pop(context);}
  }on FirebaseAuthException catch(e){if(mounted)showMsg(context,authMessage(e));}catch(e){if(mounted)showMsg(context,'İşletme oluşturulamadı: $e');}finally{if(secondary!=null){try{await secondary.delete();}catch(_){}}if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Yeni işletme kaydı')),body:ListView(padding:const EdgeInsets.all(16),children:[sectionTitle('İŞLETME BİLGİLERİ'),TextField(controller:business,decoration:const InputDecoration(labelText:'İşletme adı / ticari unvan *')),const SizedBox(height:10),TextField(controller:taxOffice,decoration:const InputDecoration(labelText:'Vergi dairesi')),const SizedBox(height:10),TextField(controller:taxNumber,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Vergi numarası')),const SizedBox(height:10),TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Telefon')),const SizedBox(height:10),TextField(controller:address,maxLines:2,decoration:const InputDecoration(labelText:'İşletme adresi')),const SizedBox(height:20),sectionTitle('İLK YÖNETİCİ HESABI'),TextField(controller:owner,decoration:const InputDecoration(labelText:'Yetkili adı soyadı *')),const SizedBox(height:10),TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Yönetici e-posta adresi *')),const SizedBox(height:10),TextField(controller:password,obscureText:hide,decoration:InputDecoration(labelText:'İlk şifre (en az 6 karakter) *',suffixIcon:IconButton(onPressed:()=>setState(()=>hide=!hide),icon:Icon(hide?Icons.visibility:Icons.visibility_off)))),const SizedBox(height:22),FilledButton.icon(onPressed:busy?null:create,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.business),label:Text(busy?'İŞLETME OLUŞTURULUYOR':'İŞLETMEYİ OLUŞTUR'),style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(vertical:16)))]));
}

class UsersPage extends StatelessWidget {
  const UsersPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateUserPage())),
      icon: const Icon(Icons.person_add), label: const Text('Personel aç')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('users').where('businessId', isEqualTo: activeBusinessId).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Hata: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
          children: snap.data!.docs.map((doc) {
            final data = doc.data();
            return Card(child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(data['name'] ?? 'Kullanıcı'),
              subtitle: Text('${data['email'] ?? ''} • ${data['role'] == 'admin' ? 'Yönetici' : 'Personel'} • ${data['active'] == false ? 'Pasif' : 'Aktif'}'),
              trailing: IconButton(icon: const Icon(Icons.tune, color: accent), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditUserPage(id: doc.id, data: data)))),
            ));
          }).toList(),
        );
      },
    ),
  );
}
class CreateUserPage extends StatefulWidget{const CreateUserPage({super.key});@override State<CreateUserPage> createState()=>_CreateUserPageState();}
class _CreateUserPageState extends State<CreateUserPage>{final name=TextEditingController(),email=TextEditingController(),pass=TextEditingController();bool busy=false;Future<void> create()async{if(name.text.trim().isEmpty||email.text.trim().isEmpty||pass.text.length<6){showMsg(context,'Ad, e-posta ve en az 6 karakterli şifre girin.');return;}setState(()=>busy=true);try{final secondary=await Firebase.initializeApp(name:'secondary-auth-${DateTime.now().millisecondsSinceEpoch}',options:Firebase.app().options);final a=FirebaseAuth.instanceFor(app:secondary);final cred=await a.createUserWithEmailAndPassword(email:email.text.trim(),password:pass.text);await db.collection('users').doc(cred.user!.uid).set({'name':name.text.trim(),'email':email.text.trim(),'role':'staff','businessId':activeBusinessId,'active':true,'permissions':{'products':false,'stock':false,'sales':false,'customers':false,'reports':false,'cash':false,'expenses':false,'attendance':false},'createdAt':FieldValue.serverTimestamp()});await a.signOut();await secondary.delete();if(mounted)Navigator.pop(context);}on FirebaseAuthException catch(e){showMsg(context,authMessage(e));}catch(e){showMsg(context,'Personel oluşturulamadı: $e');}finally{if(mounted)setState(()=>busy=false);}}
@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Yeni personel')),body:ListView(padding:const EdgeInsets.all(16),children:[TextField(controller:name,decoration:const InputDecoration(labelText:'Ad soyad')),const SizedBox(height:12),TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'E-posta')),const SizedBox(height:12),TextField(controller:pass,obscureText:true,decoration:const InputDecoration(labelText:'Geçici şifre (en az 6 karakter)')),const SizedBox(height:20),FilledButton(onPressed:busy?null:create,child:busy?const CircularProgressIndicator():const Text('PERSONEL OLUŞTUR'))]));}
class EditUserPage extends StatefulWidget{final String id;final Map<String,dynamic> data;const EditUserPage({super.key,required this.id,required this.data});@override State<EditUserPage> createState()=>_EditUserPageState();}
class _EditUserPageState extends State<EditUserPage>{late bool active;late Map<String,bool> perms;final labels={'products':'Ürün ekleme / düzenleme','stock':'Stok girişi ve çıkışı','sales':'Satış yapma','customers':'Cari hesapları görüntüleme / ödeme alma','reports':'Raporları görüntüleme','cash':'Kasa yönetimi','expenses':'Gelir-gider yönetimi','attendance':'Personel devam kayıtları'};@override void initState(){super.initState();active=widget.data['active']!=false;final p=widget.data['permissions'] as Map? ?? {};perms={for(final k in labels.keys)k:p[k]==true};}@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Personel yetkileri'),actions:[IconButton(tooltip:'Personeli sil',icon:const Icon(Icons.delete_forever,color:Colors.redAccent),onPressed:()async{final ok=await confirm(context,'Personeli sil','${widget.data['name']??'Bu personel'} hesabının işletme erişimi kaldırılacak. Devam edilsin mi?');if(ok){await db.collection('users').doc(widget.id).delete();if(context.mounted)Navigator.pop(context);}})]),body:ListView(padding:const EdgeInsets.all(16),children:[Text(widget.data['name']??'',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),Text(widget.data['email']??'',style:const TextStyle(color:muted)),const SizedBox(height:16),SwitchListTile(value:active,onChanged:(v)=>setState(()=>active=v),title:const Text('Hesap aktif')),const Divider(),...labels.entries.map((e)=>SwitchListTile(value:perms[e.key]??false,onChanged:(v)=>setState(()=>perms[e.key]=v),title:Text(e.value))),const SizedBox(height:20),FilledButton(onPressed:()async{try{await db.collection('users').doc(widget.id).update({'active':active,'permissions':perms});if(context.mounted)Navigator.pop(context);}catch(e){showMsg(context,'Yetkiler kaydedilemedi: $e');}},child:const Text('YETKİLERİ KAYDET'))]));}

String dateText(dynamic v){if(v is Timestamp){final d=v.toDate();return '${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}.${d.year} ${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';}return '-';}
Future<bool> confirm(BuildContext c,String title,String msg)async=>(await showDialog<bool>(context:c,builder:(x)=>AlertDialog(title:Text(title),content:Text(msg),actions:[TextButton(onPressed:()=>Navigator.pop(x,false),child:const Text('Vazgeç')),FilledButton(onPressed:()=>Navigator.pop(x,true),child:const Text('Onayla'))])))??false;
void showMsg(BuildContext c,String s){ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(s)));}
