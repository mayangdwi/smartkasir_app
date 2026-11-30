import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

import '../helpers/database_helper.dart';
import '../models/pelanggan.dart';

class FormPelangganPage extends StatefulWidget {
  final Pelanggan? pelanggan;
  const FormPelangganPage({super.key, this.pelanggan});

  @override
  State<FormPelangganPage> createState() => _FormPelangganPageState();
}

class _FormPelangganPageState extends State<FormPelangganPage> {
  final _formKey = GlobalKey<FormState>();
  late final _kode = TextEditingController();
  late final _nama = TextEditingController(text: widget.pelanggan?.namaPelanggan);
  late final _wa = TextEditingController(text: widget.pelanggan?.nomorWa);
  late final _alamat = TextEditingController(text: widget.pelanggan?.alamat);
  late final _latitude = TextEditingController(text: widget.pelanggan?.latitude?.toString());
  late final _longitude = TextEditingController(text: widget.pelanggan?.longitude?.toString());
  bool _loadingGps = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _kode.text = widget.pelanggan?.kodePelanggan ?? 'CUST-${1000 + Random().nextInt(9000)}';
  }

  @override
  void dispose() {
    _kode.dispose(); _nama.dispose(); _wa.dispose(); _alamat.dispose();
    _latitude.dispose(); _longitude.dispose();
    super.dispose();
  }

  Future<void> _ambilLokasi() async {
    setState(() => _loadingGps = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Aktifkan layanan lokasi pada perangkat atau browser.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Izin lokasi belum diberikan.');
      }
      final position = await Geolocator.getCurrentPosition();
      _latitude.text = position.latitude.toStringAsFixed(6);
      _longitude.text = position.longitude.toStringAsFixed(6);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lokasi tidak dapat diambil: $e')));
    } finally {
      if (mounted) setState(() => _loadingGps = false);
    }
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      // Tantangan 1: nomor lokal 08... dinormalisasi menjadi 628...
      final nomor = _wa.text.trim().replaceAll(RegExp(r'\D'), '');
      final nomorNormal = nomor.startsWith('08') ? '62${nomor.substring(1)}' : nomor;
      final pelanggan = Pelanggan(
        id: widget.pelanggan?.id,
        kodePelanggan: _kode.text.trim(),
        namaPelanggan: _nama.text.trim(),
        nomorWa: nomorNormal,
        alamat: _alamat.text.trim(),
        latitude: double.tryParse(_latitude.text.trim()),
        longitude: double.tryParse(_longitude.text.trim()),
        createdAt: widget.pelanggan?.createdAt ?? DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now()),
      );
      if (widget.pelanggan == null) {
        await DatabaseHelper.instance.insertPelanggan(pelanggan);
      } else {
        await DatabaseHelper.instance.updatePelanggan(pelanggan);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan pelanggan: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
    labelText: label, prefixIcon: Icon(icon), filled: true, fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF8FAFC),
    appBar: AppBar(title: Text(widget.pelanggan == null ? 'Tambah Pelanggan' : 'Edit Pelanggan'), backgroundColor: const Color(0xFF1E3A8A), foregroundColor: Colors.white),
    body: Form(key: _formKey, child: ListView(padding: const EdgeInsets.all(18), children: [
      TextFormField(controller: _kode, readOnly: widget.pelanggan == null, decoration: _decoration('Kode Pelanggan', Icons.badge_outlined)),
      const SizedBox(height: 14),
      TextFormField(controller: _nama, decoration: _decoration('Nama Pelanggan', Icons.person_outline), validator: (v) => v == null || v.trim().isEmpty ? 'Nama wajib diisi' : null),
      const SizedBox(height: 14),
      TextFormField(controller: _wa, keyboardType: TextInputType.phone, decoration: _decoration('Nomor WhatsApp', Icons.phone_outlined), validator: (v) => v == null || v.trim().isEmpty ? 'Nomor WhatsApp wajib diisi' : null),
      const SizedBox(height: 14),
      TextFormField(controller: _alamat, maxLines: 2, decoration: _decoration('Alamat', Icons.location_on_outlined), validator: (v) => v == null || v.trim().isEmpty ? 'Alamat wajib diisi' : null),
      const SizedBox(height: 18),
      ElevatedButton.icon(onPressed: _loadingGps ? null : _ambilLokasi, icon: _loadingGps ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.my_location), label: Text(_loadingGps ? 'Mengambil lokasi...' : 'Ambil Koordinat GPS Saat Ini')),
      const SizedBox(height: 14),
      Row(children: [Expanded(child: TextFormField(controller: _latitude, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: _decoration('Latitude', Icons.south))), const SizedBox(width: 10), Expanded(child: TextFormField(controller: _longitude, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: _decoration('Longitude', Icons.east)))]),
      const SizedBox(height: 24),
      ElevatedButton.icon(onPressed: _saving ? null : _simpan, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1E3A8A), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 15)), icon: const Icon(Icons.save), label: Text(_saving ? 'Menyimpan...' : 'Simpan Pelanggan')),
    ])),
  );
}
