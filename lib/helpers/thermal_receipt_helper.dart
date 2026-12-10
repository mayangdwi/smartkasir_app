import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/transaksi.dart';

class ThermalReceiptHelper {
  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static Widget buildProductImage(
    String source, {
    double? height,
    double? width,
    BoxFit fit = BoxFit.cover,
  }) {
    final fallback = Container(
      height: height,
      width: width,
      color: Colors.grey.shade200,
      alignment: Alignment.center,
      child: const Icon(
        Icons.inventory_2_outlined,
        size: 36,
        color: Colors.grey,
      ),
    );
    if (source.trim().isEmpty) return fallback;
    if (source.startsWith('data:image')) {
      try {
        final separator = source.indexOf(',');
        if (separator < 0) return fallback;
        final Uint8List bytes = base64Decode(source.substring(separator + 1));
        return Image.memory(
          bytes,
          height: height,
          width: width,
          fit: fit,
          errorBuilder: (_, _, _) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    }
    return Image.network(
      source,
      height: height,
      width: width,
      fit: fit,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  static Future<Map<String, String>> loadProfilToko() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'nama_toko': prefs.getString('nama_toko') ?? 'SmartKasir Poliban',
      'alamat_toko':
          prefs.getString('alamat_toko') ??
          'Jl. Brigjend H. Hasan Basry, Banjarmasin',
      'no_wa': prefs.getString('no_wa') ?? '081234567890',
      'footer_struk':
          prefs.getString('footer_struk') ??
          'Terima Kasih Atas Kunjungan Anda!',
    };
  }

  static String _center32(String value) {
    final text = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    final clipped = text.length > 32 ? text.substring(0, 32) : text;
    return clipped.padLeft((32 + clipped.length) ~/ 2).padRight(32);
  }

  static String _leftRight32(String left, String right) {
    final clippedRight = right.length > 31 ? right.substring(0, 31) : right;
    final maxLeft = 31 - clippedRight.length;
    final clippedLeft = left.length > maxLeft
        ? left.substring(0, maxLeft)
        : left;
    return clippedLeft.padRight(32 - clippedRight.length) + clippedRight;
  }

  static String _line32(String character) => List.filled(32, character).join();

  static String generateThermalText58mm({
    required Transaksi transaksi,
    required List<DetailTransaksi> details,
    required Map<String, String> profilToko,
  }) {
    final out = StringBuffer();
    final date = DateTime.tryParse(transaksi.tanggalTransaksi);
    final dateText = date == null
        ? transaksi.tanggalTransaksi
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    out
      ..writeln(_line32('='))
      ..writeln(
        _center32((profilToko['nama_toko'] ?? 'SmartKasir').toUpperCase()),
      )
      ..writeln(_center32(profilToko['alamat_toko'] ?? 'Banjarmasin'))
      ..writeln(_center32('WA: ${profilToko['no_wa'] ?? '-'}'))
      ..writeln(_line32('='))
      ..writeln(_leftRight32('Faktur:', transaksi.nomorFaktur))
      ..writeln(_leftRight32('Tanggal:', dateText))
      ..writeln(_leftRight32('Kasir:', transaksi.namaKaryawan ?? 'Kasir'))
      ..writeln(_leftRight32('Pelanggan:', transaksi.namaPelanggan ?? 'Umum'))
      ..writeln(_leftRight32('Metode:', transaksi.metodePembayaran))
      ..writeln(_line32('-'));
    for (final item in details) {
      out
        ..writeln(
          item.namaProduk.length > 32
              ? item.namaProduk.substring(0, 32)
              : item.namaProduk,
        )
        ..writeln(
          _leftRight32(
            '${item.jumlahQty} x ${_currency.format(item.hargaSatuan)}',
            _currency.format(item.subtotal),
          ),
        );
    }
    out
      ..writeln(_line32('-'))
      ..writeln(_leftRight32('Total item:', '${transaksi.totalItem} pcs'))
      ..writeln(
        _leftRight32('TOTAL:', _currency.format(transaksi.totalBelanja)),
      )
      ..writeln(
        _leftRight32('Bayar:', _currency.format(transaksi.nominalBayar)),
      )
      ..writeln(
        _leftRight32('Kembali:', _currency.format(transaksi.nominalKembali)),
      )
      ..writeln(_line32('='))
      ..writeln(_center32(profilToko['footer_struk'] ?? 'Terima kasih!'))
      ..writeln(_center32('*** LUNAS & SAH ***'));
    return out.toString();
  }

  static String generateCsvReport(List<Transaksi> transactions) {
    String escape(String value) {
      final normalized = value.replaceAll('"', '""');
      return '"$normalized"';
    }

    final out = StringBuffer()
      ..writeln(
        'Nomor Faktur,Tanggal Transaksi,Kasir,Pelanggan,Metode Pembayaran,Total Item,Total Belanja (Rp),Nominal Bayar (Rp),Kembalian (Rp)',
      );
    for (final item in transactions) {
      out.writeln(
        [
          item.nomorFaktur,
          item.tanggalTransaksi,
          item.namaKaryawan ?? 'Kasir',
          item.namaPelanggan ?? 'Pelanggan Umum',
          item.metodePembayaran,
          item.totalItem.toString(),
          item.totalBelanja.toStringAsFixed(0),
          item.nominalBayar.toStringAsFixed(0),
          item.nominalKembali.toStringAsFixed(0),
        ].map(escape).join(','),
      );
    }
    return '\uFEFF${out.toString()}';
  }

  static Future<void> showThermalPreviewDialog(
    BuildContext context, {
    required Transaksi transaksi,
    required List<DetailTransaksi> details,
  }) async {
    final profile = await loadProfilToko();
    if (!context.mounted) return;
    final receipt = generateThermalText58mm(
      transaksi: transaksi,
      details: details,
      profilToko: profile,
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Preview Struk Thermal 58 mm'),
        content: SingleChildScrollView(
          child: Container(
            width: 320,
            padding: const EdgeInsets.all(12),
            color: Colors.white,
            child: SelectableText(
              receipt,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: Colors.black,
              ),
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: receipt));
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            icon: const Icon(Icons.copy),
            label: const Text('Salin'),
          ),
          TextButton.icon(
            onPressed: () async {
              final uri = Uri.parse(
                'https://wa.me/?text=${Uri.encodeComponent('```\n$receipt\n```')}',
              );
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            icon: const Icon(Icons.chat, color: Colors.green),
            label: const Text('Kirim WA'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Preview struk siap. Sambungkan printer Bluetooth thermal untuk mencetak.',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.print),
            label: const Text('Cetak 58 mm'),
          ),
        ],
      ),
    );
  }

  static Future<void> showCsvExportDialog(
    BuildContext context, {
    required List<Transaksi> listTransaksi,
  }) async {
    final csv = generateCsvReport(listTransaksi);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ekspor Rekap Penjualan (CSV)'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: SelectableText(
              csv,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csv));
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('CSV disalin ke clipboard.')),
                );
              }
            },
            icon: const Icon(Icons.copy),
            label: const Text('Salin CSV'),
          ),
          TextButton.icon(
            onPressed: () async {
              final uri = Uri.parse(
                'https://wa.me/?text=${Uri.encodeComponent('Rekap Penjualan SmartKasir:\n$csv')}',
              );
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            icon: const Icon(Icons.share, color: Colors.green),
            label: const Text('Kirim WA'),
          ),
        ],
      ),
    );
  }
}
