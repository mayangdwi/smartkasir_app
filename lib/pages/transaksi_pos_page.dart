import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/database_helper.dart';
import '../helpers/thermal_receipt_helper.dart';
import '../models/cart_item.dart';
import '../models/pelanggan.dart';
import '../models/produk.dart';
import '../models/transaksi.dart';

class TransaksiPosPage extends StatefulWidget {
  const TransaksiPosPage({super.key});

  @override
  State<TransaksiPosPage> createState() => _TransaksiPosPageState();
}

class _TransaksiPosPageState extends State<TransaksiPosPage> {
  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  final _searchController = TextEditingController();
  final _cart = <int, CartItem>{};
  final _categories = ['Semua', 'Makanan', 'Minuman', 'Snack', 'Dessert'];

  late Future<List<Produk>> _productsFuture;
  List<Pelanggan> _customers = [];
  int? _cashierId;
  String _cashierName = 'Memuat kasir...';
  int? _customerId;
  int _selectedCategory = 0;
  String _keyword = '';

  int get _itemCount =>
      _cart.values.fold(0, (sum, item) => sum + item.kuantiti);
  double get _cartTotal =>
      _cart.values.fold(0.0, (sum, item) => sum + item.subtotal);

  @override
  void initState() {
    super.initState();
    _productsFuture = _loadProducts();
    _loadSession();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<Produk>> _loadProducts() {
    final db = DatabaseHelper.instance;
    if (_keyword.trim().isNotEmpty) {
      return db.searchProduk(_keyword.trim());
    }
    return db.getProdukByKategori(_categories[_selectedCategory]);
  }

  Future<void> _loadSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cashiers = await DatabaseHelper.instance.getAllKaryawan();
      final customers = await DatabaseHelper.instance.getAllPelanggan();
      if (!mounted) return;

      final savedId = prefs.getInt('active_cashier_id');
      final selected = cashiers.where((staff) => staff.id == savedId);
      final cashier = selected.isNotEmpty
          ? selected.first
          : (cashiers.isNotEmpty ? cashiers.first : null);
      setState(() {
        _customers = customers;
        _cashierId = cashier?.id ?? 1;
        _cashierName =
            cashier?.namaKaryawan ??
            prefs.getString('active_cashier_name') ??
            'Ahmad Kasir';
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat sesi kasir: $error')),
      );
    }
  }

  void _refreshProducts() {
    setState(() => _productsFuture = _loadProducts());
  }

  void _changeCategory(int index) {
    setState(() {
      _selectedCategory = index;
      _keyword = '';
      _searchController.clear();
      _productsFuture = _loadProducts();
    });
  }

  void _addToCart(Produk product) {
    final id = product.id;
    if (id == null) return;
    if (product.stok <= 0) {
      _message('Stok ${product.nama} habis.');
      return;
    }
    setState(() {
      final item = _cart[id];
      if (item == null) {
        _cart[id] = CartItem(produk: product);
      } else if (!item.tambahKuantiti()) {
        _message('Maksimal stok ${product.nama} adalah ${product.stok}.');
      }
    });
  }

  void _removeOne(int productId) {
    setState(() {
      final item = _cart[productId];
      if (item == null) return;
      if (item.kuantiti <= 1) {
        _cart.remove(productId);
      } else {
        item.kurangiKuantiti();
      }
    });
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Widget _buildProductCard(Produk product) {
    final id = product.id;
    final quantity = id == null ? 0 : (_cart[id]?.kuantiti ?? 0);
    final outOfStock = product.stok <= 0;
    return Card(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: quantity > 0 ? const Color(0xFF1E3A8A) : Colors.transparent,
          width: quantity > 0 ? 1.5 : 0,
        ),
      ),
      child: InkWell(
        onTap: outOfStock ? null : () => _addToCart(product),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      product.kategori,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF1E3A8A),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (quantity > 0)
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: const Color(0xFF1E3A8A),
                      child: Text(
                        '$quantity',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ThermalReceiptHelper.buildProductImage(
                  product.gambarUrl,
                  height: 82,
                  width: double.infinity,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Text(
                  product.nama,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                _currency.format(product.hargaJual),
                style: const TextStyle(
                  color: Color(0xFF1E3A8A),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Icon(
                    outOfStock
                        ? Icons.cancel_outlined
                        : Icons.inventory_2_outlined,
                    size: 14,
                    color: outOfStock
                        ? Colors.red
                        : (product.stok <= 5 ? Colors.orange : Colors.green),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    outOfStock ? 'Stok habis' : 'Stok ${product.stok}',
                    style: TextStyle(
                      fontSize: 11,
                      color: outOfStock ? Colors.red : Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCart() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          void updateCart(VoidCallback action) {
            action();
            setState(() {});
            setSheetState(() {});
            if (_cart.isEmpty) Navigator.pop(sheetContext);
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                16 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.78,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.shopping_cart,
                          color: Color(0xFF1E3A8A),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Keranjang ($_itemCount item)',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const Divider(),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _cart.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = _cart.values.elementAt(index);
                          final id = item.produk.id!;
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              item.produk.nama,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${_currency.format(item.produk.hargaJual)} × ${item.kuantiti} = ${_currency.format(item.subtotal)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Kurangi',
                                  onPressed: () =>
                                      updateCart(() => _removeOne(id)),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                Text('${item.kuantiti}'),
                                IconButton(
                                  tooltip: 'Tambah',
                                  onPressed: item.kuantiti >= item.produk.stok
                                      ? null
                                      : () => updateCart(
                                          () => _addToCart(item.produk),
                                        ),
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                                IconButton(
                                  tooltip: 'Hapus item',
                                  onPressed: () =>
                                      updateCart(() => _cart.remove(id)),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total tagihan',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          _currency.format(_cartTotal),
                          style: const TextStyle(
                            color: Color(0xFF1E3A8A),
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _cart.isEmpty
                            ? null
                            : () {
                                Navigator.pop(sheetContext);
                                _showPaymentDialog();
                              },
                        icon: const Icon(Icons.payment),
                        label: const Text('Lanjut ke Pembayaran'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showPaymentDialog() async {
    if (_cart.isEmpty) return;
    final controller = TextEditingController();
    var amountPaid = 0.0;
    var method = 'TUNAI';
    final total = _cartTotal;

    final payment = await showDialog<_PaymentInput>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final change = amountPaid - total;
          final paidInFull = amountPaid >= total;
          return AlertDialog(
            title: const Text('Pembayaran'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total: ${_currency.format(total)}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    children: ['TUNAI', 'QRIS', 'TRANSFER'].map((value) {
                      return ChoiceChip(
                        label: Text(value),
                        selected: method == value,
                        onSelected: (_) => setDialogState(() {
                          method = value;
                          if (method != 'TUNAI') {
                            amountPaid = total;
                            controller.text = total.toStringAsFixed(0);
                          } else {
                            amountPaid = 0;
                            controller.clear();
                          }
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Nominal bayar',
                      prefixText: 'Rp ',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) => setDialogState(
                      () => amountPaid = double.tryParse(value) ?? 0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      ActionChip(
                        label: const Text('Uang pas'),
                        onPressed: () => setDialogState(() {
                          amountPaid = total;
                          controller.text = total.toStringAsFixed(0);
                        }),
                      ),
                      for (final preset in [
                        20000,
                        50000,
                        100000,
                      ].where((value) => value >= total))
                        ActionChip(
                          label: Text(_currency.format(preset)),
                          onPressed: () => setDialogState(() {
                            amountPaid = preset.toDouble();
                            controller.text = '$preset';
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Kembalian'),
                      Text(
                        paidInFull
                            ? _currency.format(change)
                            : 'Kurang ${_currency.format(-change)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: paidInFull ? Colors.green : Colors.red,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: paidInFull
                    ? () => Navigator.pop(
                        dialogContext,
                        _PaymentInput(amountPaid, change, method),
                      )
                    : null,
                child: const Text('Selesaikan Transaksi'),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    if (payment != null) await _saveTransaction(payment);
  }

  Future<void> _saveTransaction(_PaymentInput payment) async {
    final cashierId = _cashierId;
    if (cashierId == null) {
      _message('Pilih kasir aktif terlebih dahulu.');
      return;
    }
    final timestamp = DateTime.now().toIso8601String();
    final total = _cartTotal;
    final itemCount = _itemCount;
    final customer = _customers.where((item) => item.id == _customerId);
    final customerName = customer.isEmpty
        ? 'Pelanggan Umum'
        : customer.first.namaPelanggan;
    final receiptLines = _cart.values
        .map((item) => '${item.produk.nama} × ${item.kuantiti}')
        .toList();

    final details = _cart.values
        .map(
          (item) => DetailTransaksi(
            idTransaksi: 0,
            idProduk: item.produk.id!,
            namaProduk: item.produk.nama,
            hargaSatuan: item.produk.hargaJual,
            jumlahQty: item.kuantiti,
            subtotal: item.subtotal,
          ),
        )
        .toList();

    try {
      final number = await DatabaseHelper.instance.generateNomorFaktur();
      final transaction = Transaksi(
        nomorFaktur: number,
        tanggalTransaksi: timestamp,
        idKaryawan: cashierId,
        idPelanggan: _customerId,
        totalItem: itemCount,
        totalBelanja: total,
        nominalBayar: payment.amount,
        nominalKembali: payment.change,
        metodePembayaran: payment.method,
        namaKaryawan: _cashierName,
        namaPelanggan: customerName,
      );
      await DatabaseHelper.instance.simpanTransaksi(transaction, details);
      if (!mounted) return;
      setState(() {
        _cart.clear();
        _customerId = null;
        _productsFuture = _loadProducts();
      });
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green),
              SizedBox(width: 8),
              Text('Transaksi Berhasil'),
            ],
          ),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Faktur: $number'),
                  Text('Kasir: $_cashierName'),
                  Text('Pelanggan: $customerName'),
                  const Divider(),
                  ...receiptLines.map(
                    (line) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(line),
                    ),
                  ),
                  const Divider(),
                  Text('Total: ${_currency.format(total)}'),
                  Text('Bayar: ${_currency.format(payment.amount)}'),
                  Text('Kembali: ${_currency.format(payment.change)}'),
                  Text('Metode: ${payment.method}'),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          ThermalReceiptHelper.showThermalPreviewDialog(
                            context,
                            transaksi: transaction,
                            details: details,
                          ),
                      icon: const Icon(Icons.print_outlined),
                      label: const Text('Struk Thermal 58 mm'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Transaksi Baru'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) _message('Transaksi gagal: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Transaksi Kasir POS'),
        centerTitle: true,
        actions: [
          if (_cart.isNotEmpty)
            IconButton(
              tooltip: 'Kosongkan keranjang',
              onPressed: () => setState(_cart.clear),
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final cashier = ListTile(
                dense: true,
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE8EEF9),
                  child: Icon(Icons.badge_outlined, color: Color(0xFF1E3A8A)),
                ),
                title: const Text(
                  'Kasir bertugas',
                  style: TextStyle(fontSize: 11),
                ),
                subtitle: Text(
                  _cashierName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              );
              final customer = DropdownButtonFormField<int?>(
                initialValue: _customerId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Pelanggan',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Pelanggan Umum'),
                  ),
                  ..._customers.map(
                    (customer) => DropdownMenuItem<int?>(
                      value: customer.id,
                      child: Text(
                        '${customer.namaPelanggan} (${customer.kodePelanggan})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() => _customerId = value),
              );
              final compact = constraints.maxWidth < 560;
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: compact
                    ? Column(children: [cashier, customer])
                    : Row(
                        children: [
                          Expanded(child: cashier),
                          const SizedBox(width: 12),
                          Expanded(child: customer),
                        ],
                      ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                _keyword = value;
                _refreshProducts();
              },
              decoration: InputDecoration(
                hintText: 'Cari nama atau kode produk...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _keyword.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          _keyword = '';
                          _refreshProducts();
                        },
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) => ChoiceChip(
                label: Text(_categories[index]),
                selected: _selectedCategory == index,
                onSelected: (_) => _changeCategory(index),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: FutureBuilder<List<Produk>>(
              future: _productsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Gagal memuat produk: ${snapshot.error}'),
                  );
                }
                final products = snapshot.data ?? [];
                if (products.isEmpty) {
                  return const Center(
                    child: Text('Tidak ada produk ditemukan.'),
                  );
                }
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = (constraints.maxWidth / 180).floor().clamp(
                      1,
                      5,
                    );
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisExtent: 240,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: products.length,
                      itemBuilder: (context, index) =>
                          _buildProductCard(products[index]),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: _cart.isEmpty
          ? null
          : SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$_itemCount item'),
                          Text(
                            _currency.format(_cartTotal),
                            style: const TextStyle(
                              color: Color(0xFF1E3A8A),
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _showCart,
                      icon: const Icon(Icons.shopping_cart_checkout),
                      label: const Text('Keranjang'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _PaymentInput {
  final double amount;
  final double change;
  final String method;

  const _PaymentInput(this.amount, this.change, this.method);
}
