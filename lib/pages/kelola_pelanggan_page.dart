import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../helpers/database_helper.dart';
import '../models/pelanggan.dart';
import 'form_pelanggan_page.dart';

class KelolaPelangganPage extends StatefulWidget {
  const KelolaPelangganPage({super.key});

  @override
  State<KelolaPelangganPage> createState() => _KelolaPelangganPageState();
}

class _KelolaPelangganPageState extends State<KelolaPelangganPage> {
  final _search = TextEditingController();
  late Future<List<Pelanggan>> _future;

  @override
  void initState() { super.initState(); _muat(); }
  @override
  void dispose() { _search.dispose(); super.dispose(); }

  void _muat() {
    _future = _search.text.trim().isEmpty
        ? DatabaseHelper.instance.getAllPelanggan()
        : DatabaseHelper.instance.searchPelanggan(_search.text.trim());
    if (mounted) setState(() {});
  }

  Future<void> _form({Pelanggan? pelanggan}) async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => FormPelangganPage(pelanggan: pelanggan)));
    if (saved == true) _muat();
  }

  Future<void> _bukaRuteGoogleMaps(Pelanggan pelanggan) async {
    final destination = pelanggan.hasLocation
        ? '${pelanggan.latitude},${pelanggan.longitude}'
        : Uri.encodeComponent(pelanggan.alamat);
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$destination&travelmode=two_wheeler');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Google Maps tidak dapat dibuka.')));
    }
  }

  Future<void> _hapus(Pelanggan item) async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Hapus pelanggan?'), content: Text('Data ${item.namaPelanggan} akan dihapus.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus'))],
    ));
    if (ok == true && item.id != null) { await DatabaseHelper.instance.deletePelanggan(item.id!); _muat(); }
  }

  Widget _kartu(Pelanggan item) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    color: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))),
    child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const CircleAvatar(backgroundColor: Color(0xFFE0F2F1), child: Icon(Icons.person, color: Color(0xFF0D9488))), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.namaPelanggan, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), Text(item.kodePelanggan, style: const TextStyle(color: Colors.grey))])),
        IconButton(tooltip: 'Edit', onPressed: () => _form(pelanggan: item), icon: const Icon(Icons.edit_outlined)), IconButton(tooltip: 'Hapus', onPressed: () => _hapus(item), icon: const Icon(Icons.delete_outline, color: Colors.red))]),
      const SizedBox(height: 10),
      Text(item.nomorWa, style: const TextStyle(fontSize: 13)),
      const SizedBox(height: 4),
      Text(item.alamat, style: const TextStyle(fontSize: 13, color: Colors.black87)),
      const SizedBox(height: 4),
      Row(children: [const Icon(Icons.place_outlined, size: 16, color: Color(0xFF0D9488)), const SizedBox(width: 4), Expanded(child: Text(item.coordinateText, style: const TextStyle(fontSize: 12, color: Colors.grey)))]),
      const SizedBox(height: 8),
      Align(alignment: Alignment.centerRight, child: FilledButton.tonalIcon(onPressed: () => _bukaRuteGoogleMaps(item), icon: const Icon(Icons.directions), label: const Text('Rute Google Maps'))),
    ])),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF8FAFC),
    appBar: AppBar(title: const Text('Pelanggan & Lokasi GPS'), backgroundColor: const Color(0xFF1E3A8A), foregroundColor: Colors.white),
    body: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: TextField(controller: _search, onChanged: (_) => _muat(), decoration: InputDecoration(hintText: 'Cari nama, nomor WA, atau kode...', prefixIcon: const Icon(Icons.search), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))))),
      Expanded(child: FutureBuilder<List<Pelanggan>>(future: _future, builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text('Gagal memuat pelanggan: ${snapshot.error}'));
        final items = snapshot.data ?? [];
        if (items.isEmpty) return const Center(child: Text('Belum ada data pelanggan.'));
        return ListView.builder(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), itemCount: items.length, itemBuilder: (_, i) => _kartu(items[i]));
      })),
    ]),
    floatingActionButton: FloatingActionButton.extended(onPressed: () => _form(), backgroundColor: const Color(0xFF1E3A8A), foregroundColor: Colors.white, icon: const Icon(Icons.add), label: const Text('Tambah Pelanggan')),
  );
}
