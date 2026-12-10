import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../helpers/database_helper.dart';
import '../helpers/thermal_receipt_helper.dart';
import '../models/transaksi.dart';

class RiwayatTransaksiPage extends StatefulWidget {
  const RiwayatTransaksiPage({super.key});

  @override
  State<RiwayatTransaksiPage> createState() => _RiwayatTransaksiPageState();
}

class _RiwayatTransaksiPageState extends State<RiwayatTransaksiPage> {
  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  late Future<List<Transaksi>> _transactions;
  late Future<Map<String, dynamic>> _summary;
  late Future<List<Map<String, dynamic>>> _topProducts;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _transactions = DatabaseHelper.instance.getAllTransaksi();
    _summary = DatabaseHelper.instance.getRingkasanOmzetHariIni();
    _topProducts = DatabaseHelper.instance.getTopProdukTerlaris(limit: 5);
  }

  Future<void> _reload() async {
    setState(_refresh);
    await Future.wait([_transactions, _summary, _topProducts]);
  }

  Future<void> _showDetails(Transaksi transaction) async {
    final details = await DatabaseHelper.instance.getDetailTransaksi(
      transaction.id!,
    );
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(transaction.nomorFaktur),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Kasir: ${transaction.namaKaryawan ?? '-'}'),
              Text('Pelanggan: ${transaction.namaPelanggan ?? 'Umum'}'),
              Text('Pembayaran: ${transaction.metodePembayaran}'),
              const Divider(),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: details.length,
                  itemBuilder: (context, index) {
                    final item = details[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item.namaProduk),
                      subtitle: Text(
                        '${item.jumlahQty} × ${_currency.format(item.hargaSatuan)}',
                      ),
                      trailing: Text(_currency.format(item.subtotal)),
                    );
                  },
                ),
              ),
              const Divider(),
              _amountRow('Total', transaction.totalBelanja),
              _amountRow('Dibayar', transaction.nominalBayar),
              _amountRow('Kembali', transaction.nominalKembali),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
          FilledButton.tonalIcon(
            onPressed: () => ThermalReceiptHelper.showThermalPreviewDialog(
              context,
              transaksi: transaction,
              details: details,
            ),
            icon: const Icon(Icons.print_outlined),
            label: const Text('Struk 58 mm'),
          ),
        ],
      ),
    );
  }

  Widget _amountRow(String label, double amount) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(label), Text(_currency.format(amount))],
    ),
  );

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final day = date.day.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day ${months[date.month - 1]} ${date.year}, $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Riwayat & Laporan'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Ekspor rekap CSV',
            onPressed: () async {
              try {
                final transactions = await _transactions;
                if (!context.mounted) return;
                await ThermalReceiptHelper.showCsvExportDialog(
                  context,
                  listTransaksi: transactions,
                );
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Gagal menyiapkan CSV: $error')),
                  );
                }
              }
            },
            icon: const Icon(Icons.table_view_outlined),
          ),
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FutureBuilder<Map<String, dynamic>>(
              future: _summary,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  );
                }
                final summary = snapshot.data!;
                return Card(
                  elevation: 1,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ringkasan Hari Ini',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        _amountRow('Omzet', summary['total_omzet'] as double),
                        _summaryRow(
                          'Jumlah transaksi',
                          '${summary['total_transaksi']}',
                        ),
                        _summaryRow(
                          'Barang terjual',
                          '${summary['total_item_terjual']} item',
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            Text(
              'Produk Terlaris',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _topProducts,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _infoCard('Analitik gagal dimuat: ${snapshot.error}');
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final products = snapshot.data!;
                if (products.isEmpty) {
                  return _infoCard('Belum ada data penjualan produk.');
                }
                return Card(
                  child: Column(
                    children: [
                      for (var index = 0; index < products.length; index++)
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: index == 0
                                ? const Color(0xFFFFF1B8)
                                : const Color(0xFFE8EEF9),
                            child: Text(
                              '#${index + 1}',
                              style: const TextStyle(
                                color: Color(0xFF1E3A8A),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text('${products[index]['nama_produk']}'),
                          subtitle: Text(
                            '${products[index]['total_qty']} terjual',
                          ),
                          trailing: Text(
                            _currency.format(
                              (products[index]['total_omzet'] as num)
                                  .toDouble(),
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            Text(
              'Daftar Transaksi',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            FutureBuilder<List<Transaksi>>(
              future: _transactions,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _infoCard('Riwayat gagal dimuat: ${snapshot.error}');
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final transactions = snapshot.data!;
                if (transactions.isEmpty) {
                  return _infoCard('Belum ada transaksi.');
                }
                return Column(
                  children: transactions.map((transaction) {
                    final date = DateTime.tryParse(
                      transaction.tanggalTransaksi,
                    );
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        onTap: () => _showDetails(transaction),
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFE8EEF9),
                          child: Icon(
                            Icons.receipt_long,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                        title: Text(
                          transaction.nomorFaktur,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${date == null ? transaction.tanggalTransaksi : _formatDate(date)}\n'
                          '${transaction.namaKaryawan ?? 'Kasir'} · ${transaction.totalItem} item',
                        ),
                        isThreeLine: true,
                        trailing: Text(
                          _currency.format(transaction.totalBelanja),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(label), Text(value)],
    ),
  );

  Widget _infoCard(String message) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Center(child: Text(message)),
    ),
  );
}
