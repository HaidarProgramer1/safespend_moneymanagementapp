import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:safespend/Tanggal/kalender.dart';
import 'package:safespend/Tanggal/formatdate.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/cekinternet.dart';

class DetailTransaksi extends StatefulWidget {
  final String transactionId;
  final Map<String, dynamic> transactionData;
  final List<Map<String, dynamic>> kategoriList;

  const DetailTransaksi({
    Key? key,
    required this.transactionId,
    required this.transactionData,
    required this.kategoriList,
  }) : super(key: key);

  @override
  State<DetailTransaksi> createState() => _DetailTransaksiState();
}

class _DetailTransaksiState extends State<DetailTransaksi> {
  final currencyFormatter =
      NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  bool isLoading = false;
  bool isEditing = false;  
  Map<String, dynamic>? currentTransactionData;

  // Controllers untuk editing
  final TextEditingController _jumlahController = TextEditingController();
  final TextEditingController _catatanController = TextEditingController();

  DateTime? _selectedDateTime;

  @override
  void initState() {
    super.initState();
    currentTransactionData = widget.transactionData;

    // Parse jumlah dengan benar dan format untuk editing
    double jumlah = 0;
    try {
      final jumlahData = currentTransactionData!['jumlah'];
      if (jumlahData is int) {
        jumlah = jumlahData.toDouble();
      } else if (jumlahData is double) {
        jumlah = jumlahData;
      } else {
        jumlah = double.parse(jumlahData.toString());
      }
    } catch (e) {
      print('Error parsing jumlah: $e');
      jumlah = 0;
    }

    // Format jumlah untuk TextField dengan titik pemisah ribuan
    _jumlahController.text = _formatCurrencyForEdit(jumlah);
    _catatanController.text = currentTransactionData!['catatan'] ?? '';

    Timestamp waktuTimestamp = currentTransactionData!['waktu'] as Timestamp;
    _selectedDateTime = waktuTimestamp.toDate();
  }

  @override
  void dispose() {
    _jumlahController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  IconData getIconFromName(String name) {
    final icon = iconMap[name];
    if (icon == null) {
      print('WARNING: No icon found for name: $name');
      return FontAwesomeIcons.circle;
    }
    return icon;
  }

  Color parseColor(dynamic colorValue) {
    try {
      if (colorValue is int) {
        return Color(colorValue);
      } else if (colorValue is String) {
        if (colorValue.startsWith('#')) {
          return Color(int.parse(colorValue.replaceAll('#', '0xFF')));
        } else if (colorValue.startsWith('0x')) {
          return Color(int.parse(colorValue));
        } else {
          return Color(int.parse(colorValue));
        }
      } else {
        return Color(colorValue.toInt());
      }
    } catch (e) {
      print('Error parsing color: $colorValue, error: $e');
      return Colors.grey;
    }
  }

  String formatCurrency(double amount) {
    try {
      return currencyFormatter.format(amount);
    } catch (e) {
      return 'Rp ${amount.toStringAsFixed(0)}';
    }
  }

  // Format currency for display 
  String _formatCurrency(double amount) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: '',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  String _formatCurrencyForEdit(double amount) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: '',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  Future<void> _refreshTransactionData() async {
    try {
      setState(() => isLoading = true);

      final doc = await FirebaseFirestore.instance
          .collection('transactions')
          .doc(widget.transactionId)
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        setState(() {
          currentTransactionData = data;
          _jumlahController.text = data['jumlah'].toString();
          _catatanController.text = data['catatan'] ?? '';

          Timestamp waktuTimestamp = data['waktu'] as Timestamp;
          _selectedDateTime = waktuTimestamp.toDate();
        });
        print('Refreshed transaction data: ${data['kategori']}');
      }
    } catch (e) {
      print('Error refreshing transaction data: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error memuat data: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> DeleteTransaksi() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
        ),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        content: SizedBox(
          height: 85.h,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hapus Transaksi',
                style: TextStyle(
                  fontFamily: 'SfPro',
                  fontSize: 20.sp,
                ),
              ),
              SizedBox(height: 12.h),
              Text('Apakah Anda yakin ingin menghapus transaksi ini?'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(foregroundColor: Colors.grey),
            child: Text(
              'BATAL',
              style: TextStyle(
                fontFamily: 'SfPro',
                color: Colors.black,
                fontSize: 13.sp,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(
              'HAPUS',
              style: TextStyle(
                fontFamily: 'SfPro',
                fontSize: 13.sp,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final hasConnection = await hasInternetConnection();
    if (!hasConnection) {
      showError("Tidak ada koneksi internet, silakan coba lagi.");
      return;
    }
    setState(() => isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('transactions')
          .doc(widget.transactionId)
          .delete();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Transaksi berhasil dihapus'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => isLoading = false);
    }
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  Future<void> _saveTransaction() async {
    final hasConnection = await hasInternetConnection();
    if (!hasConnection) {
      showError("Tidak ada koneksi internet. Coba lagi nanti.");
      return;
    }
    setState(() => isLoading = true);

    try {
      // Hapus semua titik dan konversi ke double
      String cleanAmount =
          _jumlahController.text.replaceAll('.', '').replaceAll(',', '');
      double jumlah = double.parse(cleanAmount);
      String catatan = _catatanController.text;

      if (_selectedDateTime == null) {
        throw 'Tanggal dan waktu harus dipilih';
      }

      await FirebaseFirestore.instance
          .collection('transactions')
          .doc(widget.transactionId)
          .update({
        'jumlah': jumlah,
        'catatan': catatan,
        'waktu': Timestamp.fromDate(_selectedDateTime!),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Transaksi berhasil diperbarui'),
          backgroundColor: Colors.green,
        ),
      );

      setState(() {
        currentTransactionData!['jumlah'] = jumlah;
        currentTransactionData!['catatan'] = catatan;
        currentTransactionData!['waktu'] =
            Timestamp.fromDate(_selectedDateTime!);
        isEditing = false;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => isLoading = false);
    }
  }

  void _selectDate() async {
    final selected = await Kalender(
      context: context,
      initialDate: _selectedDateTime ?? DateTime.now(),
    );

    if (selected != null) {
      setState(() {
     
        final currentTime = _selectedDateTime ?? DateTime.now();
        _selectedDateTime = DateTime(
          selected.year,
          selected.month,
          selected.day,
          currentTime.hour,
          currentTime.minute,
        );
      });
    }
  }

  // Select time  
  Future<void> _selectTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedDateTime != null
          ? TimeOfDay.fromDateTime(_selectedDateTime!)
          : TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Color(0xFF1E3A8A),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDateTime = DateTime(
          _selectedDateTime?.year ?? DateTime.now().year,
          _selectedDateTime?.month ?? DateTime.now().month,
          _selectedDateTime?.day ?? DateTime.now().day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  Widget _buildDetailView() {
    final kategori = currentTransactionData!['kategori'];

    final iconName = kategori['iconName'] ?? kategori['icon'] ?? 'circle';
    final categoryColor = parseColor(kategori['color']);
    final namaKategori = kategori['nama'] ?? 'Kategori';
    final type = kategori['type'] ?? currentTransactionData!['type'] ?? '';

    print('Building detail view with iconName: $iconName');
 
    double jumlah = 0;
    try {
      final jumlahData = currentTransactionData!['jumlah'];
      if (jumlahData is int) {
        jumlah = jumlahData.toDouble();
      } else if (jumlahData is double) {
        jumlah = jumlahData;
      } else {
        jumlah = double.parse(jumlahData.toString());
      }
    } catch (e) {
      print('Error parsing jumlah: $e');
      jumlah = 0;
    }

    final catatan = currentTransactionData!['catatan'] ?? '';
    final waktu = (currentTransactionData!['waktu'] as Timestamp).toDate();

    return SingleChildScrollView(
      padding: EdgeInsets.all(20.r),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        padding: EdgeInsets.all(20.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
 
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 60.w,
                        height: 60.h,
                        decoration: BoxDecoration(
                          color: categoryColor,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: categoryColor.withOpacity(0.3),
                              blurRadius: 1,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Center(
                          child: FaIcon(
                            getIconFromName(iconName),
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        namaKategori,
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontFamily: 'OpenSans 1',
                        ),
                      ),
                      Text(
                        type,
                        style: TextStyle(
                          fontSize: 14.sp,
                          color:
                              type == 'pemasukan' ? Colors.green : Colors.red,
                          fontFamily: 'OpenSans 2',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            SizedBox(height: 40.h),

            // Tanggal Transaksi dengan gaya BayarHutang
            isEditing
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tanggal Transaksi',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.black87,
                          fontFamily: 'OpenSans',
                        ),
                      ),
                      SizedBox(height: 10.h),
                      Row(
                        children: [
                          // Tanggal
                          Expanded(
                            flex: 2,
                            child: GestureDetector(
                              onTap: _selectDate,
                              child: Container(
                                padding: EdgeInsets.all(12.r),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                      color: Colors.grey, width: 0.3),
                                  color: Color(0xFFF5F5F5),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.calendar_today,
                                      color: Colors.grey[600],
                                      size: 20.sp,
                                    ),
                                    SizedBox(width: 8.w),
                                    Expanded(
                                      child: Text(
                                        _selectedDateTime == null
                                            ? 'Pilih Tanggal'
                                            : formatDate(_selectedDateTime!),
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          // Waktu
                          Expanded(
                            child: GestureDetector(
                              onTap: _selectTime,
                              child: Container(
                                padding: EdgeInsets.all(12.r),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                      color: Colors.grey, width: 0.3),
                                  color: Color(0xFFF5F5F5),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.access_time,
                                      color: Colors.grey[600],
                                      size: 20.sp,
                                    ),
                                    SizedBox(width: 8.w),
                                    Text(
                                      _selectedDateTime == null
                                          ? 'Pilih Waktu'
                                          : formatTime(_selectedDateTime!),
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : _buildDetailItem(
                    'Tanggal Transaksi',
                    DateFormat('EEEE, dd MMMM yyyy HH:mm', 'id_ID')
                        .format(waktu),
                  ),

            SizedBox(height: 20.h),

            // Catatan
            isEditing
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Catatan',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.black87,
                          fontFamily: 'OpenSans',
                        ),
                      ),
                      SizedBox(height: 10.h),
                      TextField(
                        controller: _catatanController,
                        style: TextStyle(
                          fontSize: 15.sp,
                          color: const Color.fromARGB(221, 63, 63, 63),
                        ),
                        decoration: InputDecoration(
                            hintText: 'Masukkan catatan (opsional)',
                            hintStyle: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 14.sp,
                            ),
                            filled: true,
                            fillColor: Color(0xFFF5F5F5),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Colors.grey[400]!,
                                width: 0.5,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Colors.grey[350]!,
                                width: 0.8,
                              ),
                            ),
                            contentPadding: EdgeInsets.all(12.r)),
                        maxLines: 3,
                      ),
                    ],
                  )
                : _buildDetailItem(
                    'Catatan',
                    catatan.isEmpty ? 'Tidak ada catatan' : catatan,
                  ),
            SizedBox(height: 20.h),

            // Jumlah
            isEditing
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Jumlah Transaksi',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.black87,
                          fontFamily: 'OpenSans',
                        ),
                      ),
                      SizedBox(height: 10.h),
                      TextField(
                        controller: _jumlahController,
                        keyboardType: TextInputType.number,
                        style: TextStyle(
                          fontSize: 15.sp,
                          color: const Color.fromARGB(221, 63, 63, 63),
                        ),
                        decoration: InputDecoration(
                            hintText: 'Masukkan jumlah transaksi',
                            hintStyle: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 14.sp,
                            ),
                            filled: true,
                            fillColor: Color(0xFFF5F5F5),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Colors.grey[400]!,
                                width: 0.5,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: Colors.grey[350]!,
                                width: 0.8,
                              ),
                            ),
                            contentPadding: EdgeInsets.all(12.r)),
                        onChanged: (value) {
                          // Hapus semua karakter non-digit
                          String digitsOnly =
                              value.replaceAll(RegExp(r'[^\d]'), '');

                          if (digitsOnly.isNotEmpty) {
                            double amount = double.tryParse(digitsOnly) ?? 0;
                            String formattedAmount =
                                _formatCurrencyForEdit(amount);

                            _jumlahController.value = TextEditingValue(
                              text: formattedAmount,
                              selection: TextSelection.collapsed(
                                offset: formattedAmount.length,
                              ),
                            );
                          } else {
                            _jumlahController.value = TextEditingValue(
                              text: '',
                              selection: TextSelection.collapsed(offset: 0),
                            );
                          }
                        },
                      ),
                    ],
                  )
                : _buildDetailItem(
                    'Jumlah',
                    formatCurrency(jumlah),
                    valueStyle: TextStyle(
                      fontSize: 16.sp,
                      fontFamily: 'Lato',
                      color: type == 'pemasukan' ? Colors.green : Colors.red,
                    ),
                  ),

            SizedBox(height: 20.h),

            if (isEditing)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        padding: EdgeInsets.symmetric(vertical: 12.r),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () {
                        // Parse dan format ulang jumlah
                        double jumlah = 0;
                        try {
                          final jumlahData = currentTransactionData!['jumlah'];
                          if (jumlahData is int) {
                            jumlah = jumlahData.toDouble();
                          } else if (jumlahData is double) {
                            jumlah = jumlahData;
                          } else {
                            jumlah = double.parse(jumlahData.toString());
                          }
                        } catch (e) {
                          jumlah = 0;
                        }

                        setState(() {
                          isEditing = false;
                          _jumlahController.text =
                              _formatCurrencyForEdit(jumlah);
                          _catatanController.text =
                              currentTransactionData!['catatan'] ?? '';
                          _selectedDateTime =
                              (currentTransactionData!['waktu'] as Timestamp)
                                  .toDate();
                        });
                      },
                      child: Text(
                        'Batal',
                        style: TextStyle(
                            color: Colors.white,
                            fontFamily: 'OpenSans',
                            fontSize: 17.sp),
                      ),
                    ),
                  ),
                  SizedBox(width: 15.w),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF03346E),
                        padding: EdgeInsets.symmetric(vertical: 12.r),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: _saveTransaction,
                      child: Text(
                        'Simpan',
                        style: TextStyle(
                            color: Colors.white,
                            fontFamily: 'OpenSans',
                            fontSize: 17.sp),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailItem(String label, String value, {TextStyle? valueStyle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey,
            fontFamily: 'OpenSans 2',
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          value,
          style: valueStyle ??
              TextStyle(
                fontSize: 16.sp,
                fontFamily: 'OpenSans 1',
              ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF021526),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Detail Transaksi',
          style: TextStyle(
              color: Colors.white, fontSize: 20.sp, fontFamily: 'OpenSans'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.red),
            onPressed: DeleteTransaksi,
          ),
          IconButton(
            icon:
                Icon(isEditing ? Icons.close : Icons.edit, color: Colors.white),
            onPressed: () {
              setState(() {
                if (isEditing) {
                  // Parse dan format ulang jumlah saat cancel edit
                  double jumlah = 0;
                  try {
                    final jumlahData = currentTransactionData!['jumlah'];
                    if (jumlahData is int) {
                      jumlah = jumlahData.toDouble();
                    } else if (jumlahData is double) {
                      jumlah = jumlahData;
                    } else {
                      jumlah = double.parse(jumlahData.toString());
                    }
                  } catch (e) {
                    jumlah = 0;
                  }

                  _jumlahController.text = _formatCurrencyForEdit(jumlah);
                  _catatanController.text =
                      currentTransactionData!['catatan'] ?? '';
                  _selectedDateTime =
                      (currentTransactionData!['waktu'] as Timestamp).toDate();
                }
                isEditing = !isEditing;
              });
            },
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : currentTransactionData != null
              ? _buildDetailView()
              : const Center(child: Text('Data tidak ditemukan')),
    );
  }
}
