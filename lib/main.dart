import 'package:flutter/material.dart';

void main() => runApp(const KosankuApp());

const green = Color(0xFF205747);
const cream = Color(0xFFF8F7F1);
const gold = Color(0xFFC88B3C);
const muted = Color(0xFF777A73);
const line = Color(0xFFE6E4DA);

class KosankuApp extends StatelessWidget {
  const KosankuApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Kosanku', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: cream,
      colorScheme: ColorScheme.fromSeed(seedColor: green),
      appBarTheme: const AppBarTheme(backgroundColor: cream, foregroundColor: green, elevation: 0),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: line)))),
    home: const KosankuHome(),
  );
}

class Room {
  final String name, detail;
  final int price, capacity, available;
  const Room(this.name, this.detail, this.price, this.capacity, this.available);
}
const rooms = [
  Room('Standard Room', 'AC • Wi-Fi • TV • Kamar mandi dalam', 350000, 2, 4),
  Room('Deluxe Room', 'AC • Wi-Fi • Smart TV • Sarapan • Balkon', 500000, 2, 2),
  Room('Family Suite', '2 Bed • AC • Wi-Fi • Ruang tamu • Sarapan', 750000, 4, 1),
];
String rupiah(int n) {
  final s = n.toString(); final b = StringBuffer();
  for (var i = 0; i < s.length; i++) { if (i > 0 && (s.length-i)%3 == 0) b.write('.'); b.write(s[i]); }
  return 'Rp $b';
}

class KosankuHome extends StatefulWidget {
  const KosankuHome({super.key});
  @override State<KosankuHome> createState() => _KosankuHomeState();
}
class _KosankuHomeState extends State<KosankuHome> {
  int page = 0, guests = 2;
  DateTime start = DateTime.now().add(const Duration(days: 1));
  DateTime end = DateTime.now().add(const Duration(days: 4));
  Room? selectedRoom;
  String? bookingCode;
  final name = TextEditingController(), phone = TextEditingController(), email = TextEditingController(), code = TextEditingController();
  int get nights => end.difference(start).inDays;
  String date(DateTime d) => '${d.day.toString().padLeft(2,'0')}/${d.month.toString().padLeft(2,'0')}/${d.year}';
  @override void dispose() { name.dispose(); phone.dispose(); email.dispose(); code.dispose(); super.dispose(); }
  Future<void> pick(bool isStart) async {
    final d = await showDatePicker(context: context, initialDate: isStart ? start : end,
      firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 1095)));
    if (d != null) setState(() { if (isStart) { start = d; if (!end.isAfter(start)) end = start.add(const Duration(days: 1)); } else { end = d; } });
  }
  void notify(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  @override Widget build(BuildContext context) {
    final views = [home(), roomList(), checkBooking(), bookingForm(), receipt(), dashboard(), reservations(), roomMaster(), reports()];
    final staff = page >= 5;
    return Scaffold(
      appBar: AppBar(title: const Text('Kosanku', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: green)),
        actions: [TextButton(onPressed: () => setState(() => page = staff ? 0 : 5), child: Text(staff ? 'Keluar' : 'Login Petugas', style: const TextStyle(color: green, fontWeight: FontWeight.w700))), const SizedBox(width: 8)]),
      body: IndexedStack(index: page, children: views),
      bottomNavigationBar: NavigationBar(
        selectedIndex: staff ? page - 5 : (page < 3 ? page : 0),
        onDestinationSelected: (i) => setState(() => page = staff ? 5+i : i),
        destinations: staff ? const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.book_outlined), label: 'Reservasi'),
          NavigationDestination(icon: Icon(Icons.bed_outlined), label: 'Kamar'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Laporan'),
        ] : const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.bed_outlined), label: 'Tipe Kamar'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Cek Booking'),
        ]),
    );
  }

  Widget home() => ListView(padding: EdgeInsets.zero, children: [
    Container(color: green, padding: const EdgeInsets.fromLTRB(24,34,24,62), child: const Column(children: [
      Text('Temukan Kenyamanan Menginap Anda', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
      SizedBox(height: 12), Text('Pesan kamar lebih mudah, lebih cepat, kapan saja Anda butuhkan.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFD4E5DC), fontSize: 15)),
    ])),
    Transform.translate(offset: const Offset(0,-32), child: Card(margin: const EdgeInsets.symmetric(horizontal:16), color: Colors.white, elevation:0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color:line)),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
        Row(children: [Expanded(child: dateBox('Tanggal Check-in', start, () => pick(true))), const SizedBox(width:10), Expanded(child: dateBox('Tanggal Check-out', end, () => pick(false)))]),
        const SizedBox(height:8), Row(children: [const Text('Jumlah tamu', style: TextStyle(color:muted)), const Spacer(),
          IconButton(onPressed: () => setState(() => guests = (guests-1).clamp(1,8).toInt()), icon: const Icon(Icons.remove_circle_outline)),
          Text('$guests Dewasa'), IconButton(onPressed: () => setState(() => guests = (guests+1).clamp(1,8).toInt()), icon: const Icon(Icons.add_circle_outline))]),
        SizedBox(width:double.infinity, child: FilledButton(style: goldStyle, onPressed: () => setState(() => page=1), child: const Text('Cari Kamar Tersedia'))),
      ])))),
    Padding(padding: const EdgeInsets.fromLTRB(20,0,20,24), child: Column(crossAxisAlignment:CrossAxisAlignment.start, children: [
      const Text('Fasilitas Unggulan', style: TextStyle(fontSize:23,fontWeight:FontWeight.bold)), const SizedBox(height:12),
      Wrap(spacing:8, runSpacing:8, children:['Wi-Fi Gratis','AC di Setiap Kamar','Sarapan Pagi','Area Parkir Luas'].map((x)=>Chip(label:Text(x),backgroundColor:const Color(0xFFEDE8D9),side:BorderSide.none)).toList()),
      const SizedBox(height:24), const Text('Pilihan Kamar',style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)), ...rooms.map(roomCard),
      const SizedBox(height:22), const Center(child:Text('© Kosanku — Penginapan nyaman, pemesanan mudah.',style:TextStyle(color:muted))),
    ])),
  ]);

  Widget dateBox(String label, DateTime d, VoidCallback onTap) => InkWell(onTap:onTap, child:InputDecorator(decoration:InputDecoration(labelText:label),child:Text(date(d))));
  Widget roomList() => ListView(padding:const EdgeInsets.all(18),children:[
    Text('Check-in ${date(start)} → Check-out ${date(end)} • $guests Dewasa',style:const TextStyle(color:muted)),
    const SizedBox(height:14),const Text('Kamar Tersedia',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)), ...rooms.map(roomCard),
  ]);
  Widget roomCard(Room r) => Card(color:Colors.white,elevation:0,margin:const EdgeInsets.only(top:14),
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15),side:const BorderSide(color:line)),
    child:Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Container(height:95,width:double.infinity,alignment:Alignment.center,decoration:BoxDecoration(color:const Color(0xFFEDE6D8),borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.king_bed_outlined,color:green,size:44)),
      const SizedBox(height:12),Text(r.name,style:const TextStyle(fontSize:21,fontWeight:FontWeight.bold)),Text(r.detail,style:const TextStyle(color:muted)),
      Chip(label:Text('Tersedia (${r.available} kamar)'),backgroundColor:const Color(0xFFDDEFE7),side:BorderSide.none),
      Row(children:[Expanded(child:Text('${rupiah(r.price)}/malam',style:const TextStyle(color:green,fontSize:19,fontWeight:FontWeight.bold))),
        FilledButton(style:goldStyle,onPressed:()=>setState(() { selectedRoom=r; page=3; }),child:const Text('Pesan Sekarang'))]),
    ])));
  Widget field(String label, TextEditingController c, String hint, {TextInputType type=TextInputType.text}) => Padding(padding:const EdgeInsets.only(bottom:13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(label,style:const TextStyle(color:muted,fontWeight:FontWeight.w600)),const SizedBox(height:6),TextField(controller:c,keyboardType:type,decoration:InputDecoration(hintText:hint)),
  ]));
  Widget bookingForm() {
    final r=selectedRoom ?? rooms.first;
    return ListView(padding:const EdgeInsets.all(18),children:[
      const Text('Formulir Reservasi',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),const SizedBox(height:16),
      field('Nama Lengkap Tamu',name,'Nama sesuai KTP'),field('Nomor Telepon',phone,'08xx-xxxx-xxxx',type:TextInputType.phone),
      field('Email',email,'nama@email.com',type:TextInputType.emailAddress),
      const Text('Jumlah Tamu',style:TextStyle(color:muted)),DropdownButtonFormField<int>(value:guests,items:List.generate(8,(i)=>DropdownMenuItem(value:i+1,child:Text('${i+1} Dewasa'))),onChanged:(v)=>setState(()=>guests=v??2)),
      const SizedBox(height:16),summary(r),const SizedBox(height:16),
      SizedBox(height:50,child:FilledButton(style:goldStyle,onPressed:(){
        if(name.text.trim().isEmpty||phone.text.trim().isEmpty||nights<1||guests>r.capacity){notify('Lengkapi data, periksa tanggal, dan sesuaikan jumlah tamu dengan kapasitas kamar.');return;}
        setState(() { bookingCode='KSK-${DateTime.now().millisecondsSinceEpoch}'; page=4; });
      },child:const Text('Kirim Reservasi'))),
    ]);
  }
  Widget summary(Room r)=>Card(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),side:const BorderSide(color:line)),
    child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Ringkasan Pesanan',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      pair('Tipe Kamar',r.name),pair('Check-in',date(start)),pair('Check-out',date(end)),pair('Jumlah Malam','$nights malam'),pair('Tarif / malam',rupiah(r.price)),pair('Total Biaya',rupiah(r.price*nights),bold:true),
    ])));
  Widget pair(String a,String b,{bool bold=false})=>Padding(padding:const EdgeInsets.symmetric(vertical:7),child:Row(children:[Expanded(child:Text(a,style:const TextStyle(color:muted))),Text(b,style:TextStyle(fontWeight:FontWeight.w700,color:bold?green:Colors.black,fontSize:bold?17:14))]));
  Widget receipt()=>Center(child:SingleChildScrollView(padding:const EdgeInsets.all(18),child:Card(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),side:const BorderSide(color:line)),
    child:Padding(padding:const EdgeInsets.all(22),child:Column(children:[
      const Icon(Icons.check_circle_outline,color:green,size:58),const SizedBox(height:12),const Text('Reservasi Berhasil Dibuat',textAlign:TextAlign.center,style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)),
      const SizedBox(height:12),Text(bookingCode??'-',style:const TextStyle(color:green,fontSize:24,fontWeight:FontWeight.bold)),
      const Chip(label:Text('Menunggu Konfirmasi'),backgroundColor:Color(0xFFFFEBD1),side:BorderSide.none),
      pair('Tipe Kamar',selectedRoom?.name??'-'),pair('Check-in / Check-out','${date(start)} – ${date(end)}'),pair('Jumlah Tamu','$guests Dewasa'),
      pair('Total Biaya',rupiah((selectedRoom??rooms.first).price*nights),bold:true),
      const SizedBox(height:12),const Text('Simpan kode booking untuk memeriksa status reservasi.',style:TextStyle(color:muted)),
      const SizedBox(height:14),Row(children:[
        Expanded(child:OutlinedButton(onPressed:(){code.text=bookingCode??'';setState(()=>page=2);},child:const Text('Cek Status Booking'))),
        const SizedBox(width:8),Expanded(child:FilledButton(style:greenStyle,onPressed:()=>setState(()=>page=0),child:const Text('Beranda'))),
      ]),
    ])))));
  Widget checkBooking()=>ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Cek Status Booking',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),const SizedBox(height:10),
    const Text('Masukkan kode booking untuk melihat status reservasi.'),const SizedBox(height:12),
    TextField(controller:code,decoration:const InputDecoration(hintText:'Masukkan kode booking')),
    const SizedBox(height:12),FilledButton(style:greenStyle,onPressed:(){
      if(bookingCode!=null&&code.text.trim()==bookingCode){showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('Status Booking'),content:Text('$bookingCode\nMenunggu Konfirmasi'),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Tutup'))]));}
      else{notify('Kode booking tidak ditemukan pada data demo ini.');}
    },child:const Text('Cari Booking')),
  ]);
  Widget dashboard()=>staffPage('Dashboard Resepsionis',[
    Wrap(spacing:10,runSpacing:10,children:[stat('5','Reservasi Baru'),stat('8','Check-in Hari Ini'),stat('6','Check-out Hari Ini'),stat('12','Kamar Kosong')]),
    const SizedBox(height:18),const Text('Reservasi Terbaru',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),reservationCards(),
  ]);
  Widget stat(String n,String label)=>SizedBox(width:155,child:Card(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:const BorderSide(color:line)),
    child:Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(n,style:const TextStyle(fontSize:28,color:green,fontWeight:FontWeight.bold)),Text(label,style:const TextStyle(color:muted))]))));
  Widget reservations()=>staffPage('Kelola Reservasi',[const TextField(decoration:InputDecoration(hintText:'Cari kode booking atau nama tamu...')),const SizedBox(height:14),reservationCards()]);
  Widget reservationCards()=>Card(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:const BorderSide(color:line)),child:Column(children:[
    reservationRow('KSK-2026-001','Budi Santoso','Deluxe (204)','Menunggu Konfirmasi'),
    reservationRow('KSK-2026-002','Siti Aminah','Standard (102)','Dikonfirmasi'),
    reservationRow('KSK-2026-003','Andi Wijaya','Family Suite (301)','Check-in'),
    reservationRow('KSK-2026-004','Dewi Lestari','Deluxe (205)','Selesai'),
  ]));
  Widget reservationRow(String id,String guest,String room,String state)=>Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(id,style:const TextStyle(color:green,fontWeight:FontWeight.bold)),Text(guest),Text(room,style:const TextStyle(color:muted)),
    Row(children:[Chip(label:Text(state),backgroundColor:const Color(0xFFFFEBD1),side:BorderSide.none),const Spacer(),TextButton(onPressed:()=>notify('Fungsi perubahan status membutuhkan database.'),child:const Text('Detail'))]),const Divider(height:4),
  ]));
  Widget roomMaster()=>staffPage('Status Kamar & Data Master',[
    const Text('Data Tipe Kamar',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    ...rooms.map((r)=>Card(color:Colors.white,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:const BorderSide(color:line)),
      child:ListTile(title:Text(r.name,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('${rupiah(r.price)} / malam • Kapasitas ${r.capacity} orang'),trailing:const Chip(label:Text('Aktif'),backgroundColor:Color(0xFFDDEFE7),side:BorderSide.none)))),
    FilledButton(style:greenStyle,onPressed:()=>notify('Pengelolaan data master memerlukan database.'),child:const Text('+ Tambah Tipe Kamar')),
    const SizedBox(height:16),const Text('Data Tamu',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    const ListTile(title:Text('Budi Santoso'),subtitle:Text('08xx-xxxx-1234 • budi@email.com')),
    const ListTile(title:Text('Siti Aminah'),subtitle:Text('08xx-xxxx-5678 • siti@email.com')),
  ]);
  Widget reports()=>staffPage('Laporan & Data Master',[
    const Text('Laporan Okupansi',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    DropdownButtonFormField<String>(value:'Desember 2026',items:['Desember 2026','November 2026','Oktober 2026'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(_ ){}),
    const SizedBox(height:12),FilledButton(style:greenStyle,onPressed:()=>notify('Laporan demo: data server belum terhubung.'),child:const Text('Cetak Laporan')),
    const SizedBox(height:14),Wrap(spacing:10,runSpacing:10,children:[stat('82%','Tingkat Okupansi'),stat('124','Total Reservasi'),stat('Rp 58,4 Jt','Pendapatan Bulan Ini')]),
  ]);
  Widget staffPage(String title,List<Widget> children)=>ListView(padding:const EdgeInsets.all(18),children:[Text(title,style:const TextStyle(fontSize:27,fontWeight:FontWeight.bold)),const SizedBox(height:14),...children]);
  ButtonStyle get goldStyle=>FilledButton.styleFrom(backgroundColor:gold,foregroundColor:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),padding:const EdgeInsets.symmetric(horizontal:16,vertical:14));
  ButtonStyle get greenStyle=>FilledButton.styleFrom(backgroundColor:green,foregroundColor:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),padding:const EdgeInsets.symmetric(horizontal:16,vertical:14));
}
