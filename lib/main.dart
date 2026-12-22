import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'kosanku_backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await KosankuBackend.initialize();
  runApp(const KosankuApp());
}

const green = Color(0xFF205747);
const cream = Color(0xFFF8F7F1);
const gold = Color(0xFFC88B3C);
const muted = Color(0xFF777A73);
const line = Color(0xFFE6E4DA);

class KosankuApp extends StatelessWidget {
  const KosankuApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Kosanku',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: cream,
      colorScheme: ColorScheme.fromSeed(seedColor: green),
      appBarTheme: const AppBarTheme(backgroundColor: cream, foregroundColor: green, elevation: 0),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: line)),
      ),
    ),
    home: const KosankuHome(),
  );
}

class Room {
  final String? id;
  final String code, name, detail;
  final int price, capacity, available, totalUnits;
  final bool active;

  const Room({
    this.id,
    required this.code,
    required this.name,
    required this.detail,
    required this.price,
    required this.capacity,
    required this.available,
    required this.totalUnits,
    this.active = true,
  });

  factory Room.fromMap(Map<String, dynamic> row, {int? available}) => Room(
    id: row['id']?.toString(),
    code: row['code']?.toString() ?? '',
    name: row['name']?.toString() ?? '',
    detail: row['description']?.toString() ?? '',
    price: (row['price_per_night'] as num?)?.toInt() ?? 0,
    capacity: (row['capacity'] as num?)?.toInt() ?? 1,
    available: available ?? (row['total_units'] as num?)?.toInt() ?? 0,
    totalUnits: (row['total_units'] as num?)?.toInt() ?? 0,
    active: row['is_active'] == true,
  );
}

const demoRooms = <Room>[
  Room(code:'STD', name:'Standard Room', detail:'AC • Wi-Fi • TV • Kamar mandi dalam', price:350000, capacity:2, available:4, totalUnits:4),
  Room(code:'DLX', name:'Deluxe Room', detail:'AC • Wi-Fi • Smart TV • Sarapan • Balkon', price:500000, capacity:2, available:2, totalUnits:2),
  Room(code:'FAM', name:'Family Suite', detail:'2 Bed • AC • Wi-Fi • Ruang tamu • Sarapan', price:750000, capacity:4, available:1, totalUnits:1),
];

String rupiah(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i=0; i<s.length; i++) {
    if (i>0 && (s.length-i)%3==0) b.write('.');
    b.write(s[i]);
  }
  return 'Rp $b';
}

String statusText(String status) => switch(status) {
  'pending' => 'Menunggu Konfirmasi',
  'confirmed' => 'Dikonfirmasi',
  'checked_in' => 'Check-in',
  'checked_out' => 'Check-out Selesai',
  'cancelled' => 'Dibatalkan',
  _ => status,
};

class KosankuHome extends StatefulWidget {
  const KosankuHome({super.key});
  @override State<KosankuHome> createState() => _KosankuHomeState();
}

class _KosankuHomeState extends State<KosankuHome> {
  int page = 0, guests = 2;
  DateTime start = DateTime.now().add(const Duration(days:1));
  DateTime end = DateTime.now().add(const Duration(days:4));
  Room? selectedRoom;
  String? bookingCode, bookingStatus = 'pending';
  int bookingTotal = 0;
  bool busy = false;
  String search = '';
  String? staffRole;
  String? staffName;
  List<Room> rooms = List.of(demoRooms);
  List<Map<String,dynamic>> reservationsData = [];
  List<Map<String,dynamic>> guestsData = [];\n  Map<String,dynamic>? reportSummary;

  final nameController = TextEditingController();
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final codeController = TextEditingController();
  final staffEmailController = TextEditingController();
  final staffPasswordController = TextEditingController();

  bool get live => KosankuBackend.enabled;
  SupabaseClient get db => KosankuBackend.client;
  int get nights => end.difference(start).inDays;
  String date(DateTime d) => '${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
  String displayDate(DateTime d) => '${d.day.toString().padLeft(2,'0')}/${d.month.toString().padLeft(2,'0')}/${d.year}';

  @override
  void initState() {
    super.initState();
    _refreshRooms();
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    emailController.dispose();
    codeController.dispose();
    staffEmailController.dispose();
    staffPasswordController.dispose();
    super.dispose();
  }

  void notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _refreshRooms() async {
    if (!live) return;
    try {
      final rows = await db.from('rooms').select().order('price_per_night');
      final availabilityRows = await db.rpc('get_room_availability', params: {
        'p_check_in': date(start),
        'p_check_out': date(end),
      }) as List<dynamic>;
      final availability = <String,int>{};
      for (final item in availabilityRows) {
        final map = Map<String,dynamic>.from(item as Map);
        availability[map['room_id'].toString()] = (map['available_units'] as num).toInt();
      }
      final loaded = (rows as List<dynamic>).map((item) {
        final map = Map<String,dynamic>.from(item as Map);
        final id = map['id'].toString();
        return Room.fromMap(map, available: availability[id] ?? 0);
      }).toList();
      if (mounted) setState(() => rooms = loaded);
    } catch (e) {
      notify('Gagal memuat kamar dari database: $e');
    }
  }

  Future<void> _refreshStaffData() async {
    if (!live) return;
    try {
      final results = await Future.wait([
        db.from('reservations')
          .select('id,booking_code,guest_name,guest_phone,guest_email,check_in,check_out,guests,total_amount,status,payment_status,created_at,rooms(name)')
          .order('created_at', ascending:false).limit(100),
        db.from('guests').select('id,full_name,phone,email,created_at,updated_at').order('full_name'),
        db.rpc('get_kosanku_report_summary', params: {
          'p_start_date': date(DateTime(DateTime.now().year, DateTime.now().month, 1)),
          'p_end_date': date(DateTime.now().add(const Duration(days: 1))),
        }),
      ]);
      if (!mounted) return;
      final summaryRows = results[2] as List<dynamic>;
      setState(() {
        reservationsData = (results[0] as List<dynamic>).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
        guestsData = (results[1] as List<dynamic>).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
        reportSummary = summaryRows.isNotEmpty ? Map<String,dynamic>.from(summaryRows.first as Map) : null;
      });
    } catch (e) {
      notify('Tidak bisa memuat data petugas. Pastikan akun memiliki role staff/admin. $e');
    }
  }

  Future<void> _goStaffTab(int index) async {
    setState(() => page = 6 + index);
    if (index == 0 || index == 1 || index == 3 || index == 4) await _refreshStaffData();
    if (index == 2) await _refreshRooms();
  }

  Future<void> _refreshAll() async {
    setState(() => busy = true);
    await _refreshRooms();
    if (page >= 6) await _refreshStaffData();
    if (mounted) setState(() => busy = false);
  }

  Future<void> chooseDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? start : end,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days:1095)),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        start = picked;
        if (!end.isAfter(start)) end = start.add(const Duration(days:1));
      } else {
        end = picked;
      }
    });
    await _refreshRooms();
  }

  Future<void> _submitBooking() async {
    final room = selectedRoom ?? rooms.first;
    if (nameController.text.trim().isEmpty || phoneController.text.trim().isEmpty ||
        nights < 1 || guests > room.capacity) {
      notify('Lengkapi nama, nomor telepon, tanggal, dan kapasitas tamu.');
      return;
    }
    setState(() => busy = true);
    try {
      if (live) {
        if (room.id == null) throw Exception('ID kamar tidak tersedia.');
        final response = await db.rpc('create_kosanku_reservation', params: {
          'p_room_id': room.id,
          'p_guest_name': nameController.text.trim(),
          'p_guest_phone': phoneController.text.trim(),
          'p_guest_email': emailController.text.trim(),
          'p_check_in': date(start),
          'p_check_out': date(end),
          'p_guests': guests,
        }) as List<dynamic>;
        if (response.isEmpty) throw Exception('Server tidak mengembalikan kode booking.');
        final result = Map<String,dynamic>.from(response.first as Map);
        bookingCode = result['booking_code'].toString();
        bookingStatus = result['status']?.toString() ?? 'pending';
        bookingTotal = (result['total_amount'] as num).toInt();
      } else {
        bookingCode = 'DEMO-KSK-${DateTime.now().millisecondsSinceEpoch}';
        bookingStatus = 'pending';
        bookingTotal = room.price * nights;
      }
      setState(() => page = 4);
      await _refreshRooms();
    } catch (e) {
      notify('Reservasi gagal: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _checkBooking() async {
    final input = codeController.text.trim().toUpperCase();
    if (input.isEmpty) { notify('Masukkan kode booking terlebih dahulu.'); return; }
    if (!live) {
      if (input == bookingCode) {
        _showBookingDialog({'booking_code':bookingCode, 'room_name':selectedRoom?.name ?? '-', 'check_in':date(start), 'check_out':date(end), 'guests':guests, 'total_amount':bookingTotal, 'status':bookingStatus ?? 'pending'});
      } else {
        notify('Kode tidak ditemukan. Mode demo hanya menyimpan booking pada sesi ini.');
      }
      return;
    }
    setState(() => busy = true);
    try {
      final response = await db.rpc('get_kosanku_booking_status', params:{'p_booking_code':input}) as List<dynamic>;
      if (response.isEmpty) { notify('Kode booking tidak ditemukan.'); return; }
      _showBookingDialog(Map<String,dynamic>.from(response.first as Map));
    } catch (e) {
      notify('Gagal memeriksa booking: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _showBookingDialog(Map<String,dynamic> row) {
    showDialog(context:context, builder:(_) => AlertDialog(
      title: const Text('Status Booking'),
      content: Column(mainAxisSize:MainAxisSize.min, crossAxisAlignment:CrossAxisAlignment.start, children:[
        Text(row['booking_code']?.toString() ?? '-'),
        const SizedBox(height:10),
        Text('Kamar: ${row['room_name'] ?? '-'}'),
        Text('Check-in: ${row['check_in'] ?? '-'}'),
        Text('Check-out: ${row['check_out'] ?? '-'}'),
        Text('Tamu: ${row['guests'] ?? '-'}'),
        Text('Total: ${rupiah((row['total_amount'] as num?)?.toInt() ?? 0)}'),
        const SizedBox(height:8),
        Chip(label:Text(statusText(row['status']?.toString() ?? '-'))),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Tutup'))],
    ));
  }

  Future<void> _openStaffLogin() async {
    setState(() => page = 5);
  }

  Future<void> _signInStaff() async {
    if (!live) {
      notify('Supabase belum dikonfigurasi. Gunakan pratinjau demo di bawah, bukan untuk operasional.');
      return;
    }
    if (staffEmailController.text.trim().isEmpty || staffPasswordController.text.isEmpty) {
      notify('Masukkan email dan password petugas.');
      return;
    }
    setState(() => busy = true);
    try {
      final auth = await db.auth.signInWithPassword(
        email:staffEmailController.text.trim(),
        password:staffPasswordController.text,
      );
      final user = auth.user;
      if (user == null) throw Exception('Akun tidak ditemukan.');
      final profile = await db.from('profiles').select('full_name,role').eq('id',user.id).maybeSingle();
      final role = profile?['role']?.toString();
      if (role != 'admin' && role != 'staff') {
        await db.auth.signOut();
        throw Exception('Akun ini belum mendapat akses petugas. Hubungi admin.');
      }
      staffRole = role;
      staffName = profile?['full_name']?.toString() ?? user.email;
      setState(() => page = 6);
      await _refreshStaffData();
      await _refreshRooms();
    } catch (e) {
      notify('Login gagal: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _logout() async {
    if (live) await db.auth.signOut();
    setState(() { page = 0; staffRole = null; staffName = null; });
  }

  Future<void> _setReservationStatus(Map<String,dynamic> row, String newStatus) async {
    if (!live) { notify('Status tidak dapat disimpan pada mode demo.'); return; }
    try {
      await db.from('reservations').update({'status':newStatus}).eq('id',row['id']);
      await _refreshStaffData();
      await _refreshRooms();
      notify('Status booking diperbarui.');
    } catch (e) {
      notify('Gagal memperbarui status: $e');
    }
  }

  Future<void> _setPaymentStatus(Map<String,dynamic> row, String newStatus) async {
    if (!live) { notify('Pembayaran hanya dapat diubah pada mode database.'); return; }
    try {
      await db.from('reservations').update({'payment_status':newStatus}).eq('id',row['id']);
      await _refreshStaffData();
      notify('Status pembayaran diperbarui.');
    } catch (e) {
      notify('Gagal memperbarui pembayaran: $e');
    }
  }

  Future<void> _editRoom(Room room) async {
    if (!live || room.id == null) { notify('Pengelolaan kamar memerlukan database aktif.'); return; }
    final price = TextEditingController(text:room.price.toString());
    final units = TextEditingController(text:room.totalUnits.toString());
    bool active = room.active;
    final saved = await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text('Ubah ${room.name}'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Harga per malam (Rupiah)')),
        const SizedBox(height:10),
        TextField(controller:units,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Jumlah unit kamar')),
        SwitchListTile(value:active,contentPadding:EdgeInsets.zero,title:const Text('Kamar aktif'),onChanged:(v)=>setDialog(()=>active=v)),
      ]),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Simpan')),
      ],
    )));
    if (saved != true) return;
    final p = int.tryParse(price.text);
    final u = int.tryParse(units.text);
    if (p == null || p < 0 || u == null || u < 0) { notify('Harga dan unit harus berupa angka yang valid.'); return; }
    try {
      await db.from('rooms').update({'price_per_night':p,'total_units':u,'is_active':active,'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',room.id!);
      await _refreshRooms();
      notify('Data kamar disimpan.');
    } catch (e) { notify('Gagal menyimpan kamar: $e'); }
  }

  Future<void> _addRoom() async {
    if (!live) { notify('Tambah kamar memerlukan database aktif.'); return; }
    final code = TextEditingController(), name = TextEditingController(), desc = TextEditingController();
    final price = TextEditingController(), capacity = TextEditingController(text:'2'), units = TextEditingController(text:'1');
    final saved = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Tambah Tipe Kamar'),
      content:SizedBox(width:360,child:SingleChildScrollView(child:Column(children:[
        TextField(controller:code,decoration:const InputDecoration(labelText:'Kode kamar (STD, DLX...)')),
        TextField(controller:name,decoration:const InputDecoration(labelText:'Nama tipe kamar')),
        TextField(controller:desc,decoration:const InputDecoration(labelText:'Deskripsi fasilitas')),
        TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Harga per malam')),
        TextField(controller:capacity,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Kapasitas tamu')),
        TextField(controller:units,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Jumlah unit kamar')),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Simpan'))],
    ));
    if (saved != true) return;
    final p=int.tryParse(price.text), c=int.tryParse(capacity.text), u=int.tryParse(units.text);
    if (code.text.trim().isEmpty || name.text.trim().isEmpty || p==null || p<0 || c==null || c<1 || u==null || u<0) {
      notify('Lengkapi semua data kamar dengan nilai yang valid.'); return;
    }
    try {
      await db.from('rooms').insert({'code':code.text.trim().toUpperCase(),'name':name.text.trim(),'description':desc.text.trim(),'price_per_night':p,'capacity':c,'total_units':u,'is_active':true});
      await _refreshRooms();
      notify('Tipe kamar berhasil ditambahkan.');
    } catch (e) { notify('Gagal menambah kamar: $e'); }
  }

  @override
  Widget build(BuildContext context) {
    final staff = page >= 6;
    final views = <Widget>[
      homePage(), roomListPage(), bookingLookupPage(), bookingFormPage(), receiptPage(),
      staffLoginPage(), dashboardPage(), reservationPage(), roomMasterPage(), guestsPage(), reportsPage(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kosanku',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800,color:green)),
        actions:[
          if (live) Padding(padding:const EdgeInsets.symmetric(vertical:14),child:const Chip(label:Text('ONLINE'),backgroundColor:Color(0xFFDDEFE7),side:BorderSide.none)),
          if (staff || page==5) IconButton(onPressed:busy?null:_refreshAll,tooltip:'Segarkan data',icon:const Icon(Icons.refresh)),
          if (staff) TextButton(onPressed:_logout,child:const Text('Keluar',style:TextStyle(color:green,fontWeight:FontWeight.w700)))
          else if (page != 5) TextButton(onPressed:_openStaffLogin,child:const Text('Login Petugas',style:TextStyle(color:green,fontWeight:FontWeight.w700))),
          const SizedBox(width:8),
        ],
      ),
      body:Stack(children:[
        IndexedStack(index:page,children:views),
        if (busy) const Align(alignment:Alignment.topCenter,child:LinearProgressIndicator(minHeight:2,color:gold)),
      ]),
      bottomNavigationBar: page==5 ? null : staff
        ? NavigationBar(
            selectedIndex:page-6,
            onDestinationSelected:_goStaffTab,
            destinations:const[
              NavigationDestination(icon:Icon(Icons.dashboard_outlined),label:'Dashboard'),
              NavigationDestination(icon:Icon(Icons.book_outlined),label:'Reservasi'),
              NavigationDestination(icon:Icon(Icons.bed_outlined),label:'Kamar'),
              NavigationDestination(icon:Icon(Icons.people_outline),label:'Tamu'),
              NavigationDestination(icon:Icon(Icons.bar_chart),label:'Laporan'),
            ],
          )
        : NavigationBar(
            selectedIndex:page<3?page:0,
            onDestinationSelected:(i)=>setState(()=>page=i),
            destinations:const[
              NavigationDestination(icon:Icon(Icons.home_outlined),label:'Beranda'),
              NavigationDestination(icon:Icon(Icons.bed_outlined),label:'Kamar'),
              NavigationDestination(icon:Icon(Icons.search),label:'Cek Booking'),
            ],
          ),
    );
  }

  Widget modeNotice() => Container(
    margin:const EdgeInsets.only(bottom:14),
    padding:const EdgeInsets.all(12),
    decoration:BoxDecoration(color:live?const Color(0xFFDDEFE7):const Color(0xFFFFEBD1),borderRadius:BorderRadius.circular(10)),
    child:Row(children:[
      Icon(live?Icons.cloud_done_outlined:Icons.info_outline,color:green),
      const SizedBox(width:8),
      Expanded(child:Text(live?'Data kamar terhubung ke database online.':'Mode pratinjau: belum terhubung ke database online.',style:const TextStyle(fontSize:12,color:green))),
    ]),
  );

  Widget homePage() => ListView(padding:EdgeInsets.zero,children:[
    Container(color:green,padding:const EdgeInsets.fromLTRB(24,34,24,62),child:const Column(children:[
      Text('Temukan Kenyamanan Menginap Anda',textAlign:TextAlign.center,style:TextStyle(color:Colors.white,fontSize:28,fontWeight:FontWeight.bold)),
      SizedBox(height:12),
      Text('Pesan kamar lebih mudah, lebih cepat, kapan saja Anda butuhkan.',textAlign:TextAlign.center,style:TextStyle(color:Color(0xFFD4E5DC),fontSize:15)),
    ])),
    Transform.translate(offset:const Offset(0,-32),child:Card(margin:const EdgeInsets.symmetric(horizontal:16),color:Colors.white,elevation:0,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:const BorderSide(color:line)),
      child:Padding(padding:const EdgeInsets.all(16),child:Column(children:[
        Row(children:[Expanded(child:dateBox('Tanggal Check-in',start,()=>chooseDate(true))),const SizedBox(width:10),Expanded(child:dateBox('Tanggal Check-out',end,()=>chooseDate(false)))]),
        const SizedBox(height:8),Row(children:[
          const Text('Jumlah tamu',style:TextStyle(color:muted)),const Spacer(),
          IconButton(onPressed:()=>setState(()=>guests=(guests-1).clamp(1,8).toInt()),icon:const Icon(Icons.remove_circle_outline)),
          Text('$guests Dewasa'),
          IconButton(onPressed:()=>setState(()=>guests=(guests+1).clamp(1,8).toInt()),icon:const Icon(Icons.add_circle_outline)),
        ]),
        SizedBox(width:double.infinity,child:FilledButton(style:goldStyle,onPressed:()=>setState(()=>page=1),child:const Text('Cari Kamar Tersedia'))),
      ])))),
    Padding(padding:const EdgeInsets.fromLTRB(20,0,20,24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      modeNotice(),
      const Text('Fasilitas Unggulan',style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)),
      const SizedBox(height:12),
      Wrap(spacing:8,runSpacing:8,children:['Wi-Fi Gratis','AC di Setiap Kamar','Sarapan Pagi','Area Parkir Luas'].map((x)=>Chip(label:Text(x),backgroundColor:const Color(0xFFEDE8D9),side:BorderSide.none)).toList()),
      const SizedBox(height:24),
      const Text('Pilihan Kamar',style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)),
      ...rooms.take(3).map(roomCard),
      const SizedBox(height:22),
      const Center(child:Text('© Kosanku — Penginapan nyaman, pemesanan mudah.',style:TextStyle(color:muted))),
    ])),
  ]);

  Widget dateBox(String label,DateTime value,VoidCallback onTap)=>InkWell(onTap:onTap,child:InputDecorator(decoration:InputDecoration(labelText:label),child:Text(displayDate(value))));
  Widget roomListPage()=>ListView(padding:const EdgeInsets.all(18),children:[
    modeNotice(),
    Text('Check-in ${displayDate(start)} → Check-out ${displayDate(end)} • $guests Dewasa',style:const TextStyle(color:muted)),
    const SizedBox(height:14),
    const Text('Kamar Tersedia',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),
    if(rooms.isEmpty) const Padding(padding:EdgeInsets.all(24),child:Text('Belum ada tipe kamar aktif.')),
    ...rooms.map(roomCard),
  ]);

  Widget roomCard(Room r)=>Card(color:Colors.white,elevation:0,margin:const EdgeInsets.only(top:14),
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15),side:const BorderSide(color:line)),
    child:Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Container(height:95,width:double.infinity,alignment:Alignment.center,decoration:BoxDecoration(color:const Color(0xFFEDE6D8),borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.king_bed_outlined,color:green,size:44)),
      const SizedBox(height:12),
      Text(r.name,style:const TextStyle(fontSize:21,fontWeight:FontWeight.bold)),
      Text(r.detail,style:const TextStyle(color:muted)),
      Chip(label:Text(r.available>0?'Tersedia (${r.available} kamar)':'Tidak tersedia'),backgroundColor:r.available>0?const Color(0xFFDDEFE7):const Color(0xFFFFEBD1),side:BorderSide.none),
      Row(children:[
        Expanded(child:Text('${rupiah(r.price)}/malam',style:const TextStyle(color:green,fontSize:19,fontWeight:FontWeight.bold))),
        FilledButton(style:goldStyle,onPressed:r.available<1?null:()=>setState(() { selectedRoom=r; if(guests>r.capacity) guests=r.capacity; page=3; }),child:const Text('Pesan Sekarang')),
      ]),
    ])));

  Widget field(String label,TextEditingController controller,String hint,{TextInputType type=TextInputType.text,bool obscure=false})=>Padding(padding:const EdgeInsets.only(bottom:13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(label,style:const TextStyle(color:muted,fontWeight:FontWeight.w600)),
    const SizedBox(height:6),TextField(controller:controller,keyboardType:type,obscureText:obscure,decoration:InputDecoration(hintText:hint)),
  ]));

  Widget bookingFormPage(){
    if (rooms.isEmpty) return ListView(padding:const EdgeInsets.all(18),children:[
      const Text('Belum ada tipe kamar aktif. Silakan hubungi petugas.'),
    ]);
    final room=selectedRoom??rooms.first;
    return ListView(padding:const EdgeInsets.all(18),children:[
      const Text('Formulir Reservasi',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),
      const SizedBox(height:16),
      field('Nama Lengkap Tamu',nameController,'Nama sesuai KTP'),
      field('Nomor Telepon',phoneController,'08xx-xxxx-xxxx',type:TextInputType.phone),
      field('Email',emailController,'nama@email.com',type:TextInputType.emailAddress),
      const Text('Jumlah Tamu',style:TextStyle(color:muted)),
      DropdownButtonFormField<int>(value:guests,items:List.generate(room.capacity,(i)=>DropdownMenuItem(value:i+1,child:Text('${i+1} Dewasa'))),onChanged:(v)=>setState(()=>guests=v??1)),
      const SizedBox(height:16),summary(room),const SizedBox(height:16),
      SizedBox(height:50,child:FilledButton(style:goldStyle,onPressed:busy?null:_submitBooking,child:const Text('Kirim Reservasi'))),
    ]);
  }

  Widget summary(Room r)=>Card(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),side:const BorderSide(color:line)),
    child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Ringkasan Pesanan',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      pair('Tipe Kamar',r.name),pair('Check-in',displayDate(start)),pair('Check-out',displayDate(end)),
      pair('Jumlah Malam','$nights malam'),pair('Tarif / malam',rupiah(r.price)),pair('Total Biaya',rupiah(r.price*nights),bold:true),
    ])));

  Widget pair(String a,String b,{bool bold=false})=>Padding(padding:const EdgeInsets.symmetric(vertical:7),child:Row(children:[
    Expanded(child:Text(a,style:const TextStyle(color:muted))),
    Text(b,style:TextStyle(fontWeight:FontWeight.w700,color:bold?green:Colors.black,fontSize:bold?17:14)),
  ]));

  Widget receiptPage()=>Center(child:SingleChildScrollView(padding:const EdgeInsets.all(18),child:Card(color:Colors.white,elevation:0,
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),side:const BorderSide(color:line)),
    child:Padding(padding:const EdgeInsets.all(22),child:Column(children:[
      const Icon(Icons.check_circle_outline,color:green,size:58),
      const SizedBox(height:12),
      const Text('Reservasi Berhasil Dibuat',textAlign:TextAlign.center,style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)),
      const SizedBox(height:12),
      SelectableText(bookingCode??'-',style:const TextStyle(color:green,fontSize:22,fontWeight:FontWeight.bold)),
      Chip(label:Text(statusText(bookingStatus??'pending')),backgroundColor:const Color(0xFFFFEBD1),side:BorderSide.none),
      pair('Tipe Kamar',selectedRoom?.name??'-'),
      pair('Check-in / Check-out','${displayDate(start)} – ${displayDate(end)}'),
      pair('Jumlah Tamu','$guests Dewasa'),
      pair('Total Biaya',rupiah(bookingTotal),bold:true),
      const SizedBox(height:12),
      const Text('Simpan kode booking untuk memeriksa status reservasi.',style:TextStyle(color:muted)),
      const SizedBox(height:14),
      Row(children:[
        Expanded(child:OutlinedButton(onPressed:(){codeController.text=bookingCode??'';setState(()=>page=2);},child:const Text('Cek Status Booking'))),
        const SizedBox(width:8),
        Expanded(child:FilledButton(style:greenStyle,onPressed:()=>setState(()=>page=0),child:const Text('Beranda'))),
      ]),
    ])))));

  Widget bookingLookupPage()=>ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Cek Status Booking',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),
    const SizedBox(height:10),
    const Text('Masukkan kode booking untuk melihat status reservasi.'),
    const SizedBox(height:12),
    TextField(controller:codeController,decoration:const InputDecoration(hintText:'Masukkan kode booking')),
    const SizedBox(height:12),
    FilledButton(style:greenStyle,onPressed:busy?null:_checkBooking,child:const Text('Cari Booking')),
  ]);

  Widget staffLoginPage()=>ListView(padding:const EdgeInsets.all(20),children:[
    const Text('Login Petugas',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),
    const SizedBox(height:8),
    modeNotice(),
    if(live)...[
      field('Email Petugas',staffEmailController,'admin@email.com',type:TextInputType.emailAddress),
      field('Password',staffPasswordController,'Masukkan password',type:TextInputType.visiblePassword,obscure:true),
      FilledButton(style:greenStyle,onPressed:busy?null:_signInStaff,child:const Text('Masuk ke Dashboard')),
      const SizedBox(height:10),
      const Text('Akun harus dibuat melalui Supabase Authentication dan diberi role admin/staff di tabel profiles.',style:TextStyle(color:muted)),
    ]else...[
      const Text('Database Supabase belum terhubung. Dashboard ini hanya untuk melihat tampilan contoh dan tidak memiliki autentikasi atau penyimpanan online.',style:TextStyle(color:muted)),
      const SizedBox(height:12),
      OutlinedButton(onPressed:()=>setState(()=>page=6),child:const Text('Pratinjau Dashboard Demo')),
    ],
  ]);

  Widget stat(String value,String label)=>SizedBox(width:155,child:Card(color:Colors.white,elevation:0,
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:const BorderSide(color:line)),
    child:Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(value,style:const TextStyle(fontSize:26,color:green,fontWeight:FontWeight.bold)),
      Text(label,style:const TextStyle(color:muted)),
    ]))));

  Widget dashboardPage(){
    final pending=live?reservationsData.where((r)=>r['status']=='pending').length:5;
    final inToday=live?reservationsData.where((r)=>r['status']=='checked_in').length:8;
    final outToday=live?reservationsData.where((r)=>r['status']=='checked_out').length:6;
    final vacant=rooms.fold<int>(0,(sum,r)=>sum+r.available);
    return staffPage('Dashboard Resepsionis',[
      modeNotice(),
      if(live) Text('Halo, ${staffName??'Petugas'} • ${staffRole??'staff'}',style:const TextStyle(color:muted)),
      Wrap(spacing:10,runSpacing:10,children:[
        stat('$pending','Reservasi Menunggu'),
        stat('$inToday','Sudah Check-in'),
        stat('$outToday','Sudah Check-out'),
        stat('$vacant','Unit Kamar Tersedia'),
      ]),
      const SizedBox(height:18),
      const Text('Reservasi Terbaru',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
      reservationCards(),
    ]);
  }

  Widget reservationPage()=>staffPage('Kelola Reservasi',[
    modeNotice(),
    TextField(decoration:const InputDecoration(hintText:'Cari kode booking, nama, atau telepon...'),onChanged:(v)=>setState(()=>search=v.toLowerCase())),
    const SizedBox(height:12),
    reservationCards(),
  ]);

  Widget reservationCards(){
    if(!live){
      return Card(color:Colors.white,elevation:0,child:Column(children:[
        _demoReservation('KSK-DEMO-001','Budi Santoso','Deluxe Room','pending'),
        _demoReservation('KSK-DEMO-002','Siti Aminah','Standard Room','confirmed'),
      ]));
    }
    final found=reservationsData.where((r){
      final q=search;
      return q.isEmpty ||
        r['booking_code'].toString().toLowerCase().contains(q) ||
        r['guest_name'].toString().toLowerCase().contains(q) ||
        r['guest_phone'].toString().toLowerCase().contains(q);
    }).toList();
    if(found.isEmpty) return const Padding(padding:EdgeInsets.all(20),child:Text('Belum ada reservasi yang cocok.'));
    return Column(children:found.map(_reservationCard).toList());
  }

  Widget _demoReservation(String code,String guest,String room,String status)=>ListTile(
    title:Text(code,style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
    subtitle:Text('$guest • $room • ${statusText(status)}'),
  );

  Widget _reservationCard(Map<String,dynamic> row){
    final roomData=row['rooms'];
    final roomName=roomData is Map ? roomData['name']?.toString()??'-' : '-';
    final status=row['status']?.toString()??'pending';
    final paid=row['payment_status']?.toString()??'unpaid';
    return Card(color:Colors.white,elevation:0,margin:const EdgeInsets.only(bottom:10),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:const BorderSide(color:line)),
      child:Padding(padding:const EdgeInsets.all(13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(row['booking_code']?.toString()??'-',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
        const SizedBox(height:4),
        Text(row['guest_name']?.toString()??'-',style:const TextStyle(fontWeight:FontWeight.w700)),
        Text('$roomName • ${row['guest_phone']??'-'}',style:const TextStyle(color:muted)),
        Text('${row['check_in']??'-'} → ${row['check_out']??'-'} • ${row['guests']??'-'} tamu'),
        Text('Total: ${rupiah((row['total_amount'] as num?)?.toInt()??0)}'),
        Wrap(spacing:6,runSpacing:2,children:[
          Chip(label:Text(statusText(status)),backgroundColor:const Color(0xFFFFEBD1),side:BorderSide.none),
          Chip(label:Text(paid=='paid'?'Sudah Dibayar':'Belum Dibayar'),backgroundColor:paid=='paid'?const Color(0xFFDDEFE7):const Color(0xFFF0EDE4),side:BorderSide.none),
        ]),
        DropdownButtonFormField<String>(
          value:status,
          decoration:const InputDecoration(labelText:'Ubah status reservasi'),
          items:const [
            DropdownMenuItem(value:'pending',child:Text('Menunggu Konfirmasi')),
            DropdownMenuItem(value:'confirmed',child:Text('Dikonfirmasi')),
            DropdownMenuItem(value:'checked_in',child:Text('Check-in')),
            DropdownMenuItem(value:'checked_out',child:Text('Check-out Selesai')),
            DropdownMenuItem(value:'cancelled',child:Text('Dibatalkan')),
          ],
          onChanged:(v){if(v!=null && v!=status) _setReservationStatus(row,v);},
        ),
        const SizedBox(height:8),
        DropdownButtonFormField<String>(
          value:paid,
          decoration:const InputDecoration(labelText:'Status pembayaran'),
          items:const [
            DropdownMenuItem(value:'unpaid',child:Text('Belum Dibayar')),
            DropdownMenuItem(value:'paid',child:Text('Sudah Dibayar')),
            DropdownMenuItem(value:'refunded',child:Text('Dikembalikan')),
          ],
          onChanged:(v){if(v!=null && v!=paid) _setPaymentStatus(row,v);},
        ),
      ])));
  }

  Widget roomMasterPage()=>staffPage('Status Kamar & Data Master',[
    modeNotice(),
    if(live) FilledButton.icon(style:greenStyle,onPressed:_addRoom,icon:const Icon(Icons.add),label:const Text('Tambah Tipe Kamar')),
    if(rooms.isEmpty) const Text('Belum ada tipe kamar.'),
    ...rooms.map((r)=>Card(color:Colors.white,elevation:0,margin:const EdgeInsets.only(bottom:9),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:const BorderSide(color:line)),
      child:ListTile(
        title:Text(r.name,style:const TextStyle(fontWeight:FontWeight.bold)),
        subtitle:Text('${rupiah(r.price)} / malam • kapasitas ${r.capacity} • ${r.available}/${r.totalUnits} tersedia'),
        trailing:live?IconButton(icon:const Icon(Icons.edit_outlined,color:green),onPressed:()=>_editRoom(r)):const Chip(label:Text('Demo')),
      ))),
  ]);

  Widget guestsPage()=>staffPage('Data Tamu',[
    modeNotice(),
    if(!live) const Text('Data tamu contoh akan muncul setelah database terhubung.'),
    if(live && guestsData.isEmpty) const Text('Belum ada data tamu. Data akan tercatat setelah reservasi dibuat.'),
    ...guestsData.map((g)=>Card(color:Colors.white,elevation:0,child:ListTile(
      leading:const CircleAvatar(backgroundColor:Color(0xFFDDEFE7),child:Icon(Icons.person_outline,color:green)),
      title:Text(g['full_name']?.toString()??'-'),
      subtitle:Text('${g['phone']??'-'} • ${g['email']??'-'}'),
    ))),
  ]);

  Widget reportsPage(){
    final report = reportSummary ?? const <String,dynamic>{};
    final paid = live ? (report['paid_revenue'] as num?)?.toInt() ?? 0 : 58400000;
    final count = live ? (report['total_reservations'] as num?)?.toInt() ?? 0 : 124;
    final pending = live ? (report['pending_reservations'] as num?)?.toInt() ?? 0 : 5;
    final checkedIn = live ? (report['checked_in_reservations'] as num?)?.toInt() ?? 0 : 8;
    final guestsCount = live ? (report['total_guests'] as num?)?.toInt() ?? 0 : 36;
    return staffPage('Laporan & Data Master',[
      modeNotice(),
      const Text('Ringkasan Bulan Ini',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
      Wrap(spacing:10,runSpacing:10,children:[
        stat('$count','Total Reservasi'),
        stat('$pending','Menunggu Konfirmasi'),
        stat('$checkedIn','Sedang Check-in'),
        stat(rupiah(paid),'Pendapatan Dibayar'),
        stat('$guestsCount','Total Tamu'),
        stat('${rooms.length}','Tipe Kamar'),
      ]),
      const SizedBox(height:12),
      const Text('Data laporan diambil dari reservasi pada bulan berjalan. Pendapatan menghitung transaksi yang ditandai sudah dibayar.',style:TextStyle(color:muted)),
      const SizedBox(height:12),
      FilledButton(style:greenStyle,onPressed:_refreshAll,child:const Text('Perbarui Laporan')),
    ]);
  }

  Widget staffPage(String title,List<Widget> children)=>ListView(padding:const EdgeInsets.all(18),children:[
    Text(title,style:const TextStyle(fontSize:27,fontWeight:FontWeight.bold)),
    const SizedBox(height:14),...children,
  ]);

  ButtonStyle get goldStyle=>FilledButton.styleFrom(backgroundColor:gold,foregroundColor:Colors.white,
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),padding:const EdgeInsets.symmetric(horizontal:16,vertical:14));
  ButtonStyle get greenStyle=>FilledButton.styleFrom(backgroundColor:green,foregroundColor:Colors.white,
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),padding:const EdgeInsets.symmetric(horizontal:16,vertical:14));
}
