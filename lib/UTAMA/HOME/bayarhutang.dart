import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/cekinternet.dart';

class BayarHutang extends StatefulWidget {
  final String documentId;
  final String jenisTransaksi;
  final double totalSaldo;
  final String namaTransaksi;

  const BayarHutang({
    Key? key,
    required this.documentId,
    required this.jenisTransaksi,
    required this.totalSaldo,
    required this.namaTransaksi,
  }) : super(key: key);

  @override
  State<BayarHutang> createState() => _BayarHutangState();
}

class _BayarHutangState extends State<BayarHutang> {
  final TextEditingController _jumlahController = TextEditingController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  DateTime selectedDate = DateTime.now();
  TimeOfDay selectedTime = TimeOfDay.now();
  bool isLoading = false;
  double paidAmount = 0.0;
  bool isSubmitting = false;
  @override
  void initState() {
    super.initState();
    selectedDate = DateTime.now();
    selectedTime = TimeOfDay.now();
    _fetchPaidAmount();

    // Listen to real-time updates
    _listenToPaidAmount();
  }

  @override
  void dispose() {
    _jumlahController.dispose();
    super.dispose();
  }

  // Listen to real-time changes in payment data
  void _listenToPaidAmount() {
    _firestore
        .collection(widget.jenisTransaksi)
        .doc(widget.documentId)
        .snapshots()
        .listen((DocumentSnapshot doc) {
      if (doc.exists && mounted) {
        _calculatePaidAmount(doc);
      }
    });
  }

  Future<void> _fetchPaidAmount() async {
    try {
      DocumentSnapshot doc = await _firestore
          .collection(widget.jenisTransaksi)
          .doc(widget.documentId)
          .get();

      if (doc.exists) {
        _calculatePaidAmount(doc);
      }
    } catch (e) {
      print('Error fetching payment info: $e');
    }
  }

  void _calculatePaidAmount(DocumentSnapshot doc) {
    try {
      Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
      double totalBayar = 0;

      data.forEach((key, value) {
        if (key.startsWith('bayar') &&
            key != 'bayar' &&
            value is Map<String, dynamic>) {
          dynamic jumlahValue = value['jumlah'];
          if (jumlahValue != null) {
            if (jumlahValue is num) {
              totalBayar += jumlahValue.toDouble();
            }
          }
        }
      });

      if (mounted) {
        setState(() {
          paidAmount = totalBayar;
        });
      }
    } catch (e) {
      print('Error calculating paid amount: $e');
    }
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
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
    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
      });
    }
  }

  Future<void> _selectTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: selectedTime,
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
    if (picked != null && picked != selectedTime) {
      setState(() {
        selectedTime = picked;
      });
    }
  }

  bool _isFullyPaid(double newPayment) {
    double totalPaid = paidAmount + newPayment;
    return totalPaid >= widget.totalSaldo;
  }

  String _formatCurrency(double amount) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: '',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  String _formatDate(DateTime date) {
    final List<String> days = [
      'Minggu',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu'
    ];
    final List<String> months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember'
    ];

    String dayName = days[date.weekday % 7];
    String monthName = months[date.month - 1];

    return '$dayName, ${date.day} $monthName ${date.year}';
  }

  String _formatTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  Future<int> _getNextPaymentNumber() async {
    try {
      DocumentSnapshot doc = await _firestore
          .collection(widget.jenisTransaksi)
          .doc(widget.documentId)
          .get();

      if (doc.exists) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        int maxNumber = 0;

        data.forEach((key, value) {
          if (key.startsWith('bayar') && key != 'bayar') {
            String numberStr = key.substring(5); // Remove 'bayar'
            int? number = int.tryParse(numberStr);
            if (number != null && number > maxNumber) {
              maxNumber = number;
            }
          }
        });

        return maxNumber + 1;
      }
      return 1;
    } catch (e) {
      print('Error getting next payment number: $e');
      return 1;
    }
  }

  void showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  Future<void> _simpanPembayaran() async {
    if (isSubmitting) return; // Cegah submit dobel
    setState(() => isSubmitting = true); // Mulai proses

    // CEK INTERNET DULU
    final hasConnection = await hasInternetConnection();
    if (!hasConnection) {
      showError("Tidak ada koneksi internet. Coba lagi nanti.");
      return;
    }
    
    if (_jumlahController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Masukkan jumlah pembayaran'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => isSubmitting = false); // Reset tombol
      return;
    }

    double jumlahBayar =
        double.tryParse(_jumlahController.text.replaceAll('.', '')) ?? 0;

    if (jumlahBayar <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Jumlah pembayaran harus lebih dari 0'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => isSubmitting = false); // Reset tombol
      return;
    }

    double sisaSaldo = widget.totalSaldo - paidAmount;

    if (jumlahBayar > sisaSaldo) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Jumlah pembayaran melebihi sisa saldo. Sisa saldo: ${_formatCurrency(sisaSaldo)}'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => isSubmitting = false); // Reset tombol
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      DateTime combinedDateTime = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        selectedTime.hour,
        selectedTime.minute,
      );

      int paymentNumber = await _getNextPaymentNumber();
      String fieldName = 'bayar$paymentNumber';

      Map<String, dynamic> paymentData = {
        'jumlah': jumlahBayar,
        'tanggal': Timestamp.fromDate(combinedDateTime),
      };

      // Cek apakah setelah pembayaran ini akan lunas
      double totalSetelahBayar = paidAmount + jumlahBayar;
      bool akanLunas = totalSetelahBayar >= widget.totalSaldo;

      Map<String, dynamic> updateData = {
        fieldName: paymentData,
      };

      // Tambahkan status lunas jika sudah mencapai target
      if (akanLunas) {
        updateData['status'] = 'lunas';
      }

      await _firestore
          .collection(widget.jenisTransaksi)
          .doc(widget.documentId)
          .update(updateData);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pembayaran berhasil disimpan'),
          backgroundColor: Colors.green,
        ),
      );

      _jumlahController.clear();

      Navigator.pop(context, true);
    } catch (e) {
      print('Error saving payment: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan pembayaran: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }

    setState(() {
      isLoading = false;
    });
  }

  double _calculateProgressPercentage() {
    if (widget.totalSaldo <= 0) return 0.0;

    double percentage = paidAmount / widget.totalSaldo;
    return percentage.clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    double currentProgressPercentage = _calculateProgressPercentage();
    double remainingAmount = widget.totalSaldo - paidAmount;

    return Scaffold(
      backgroundColor: Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Color(0xFF021526),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Bayar ${widget.jenisTransaksi == 'hutang' ? 'Hutang' : 'Piutang'}',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20.sp,
            fontFamily: 'OpenSans',
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(20.r),
          child: Column(
            children: [
              // Progress info and bar container
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(18.r),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey, width: 0.3),
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Payment summary
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.jenisTransaksi == 'piutang'
                                  ? 'Dibayar'
                                  : 'Terbayar',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.black54,
                                fontFamily: 'OpenSans 1',
                              ),
                            ),
                            Text(
                              'Rp. ${_formatCurrency(paidAmount)}',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.green,
                                fontFamily: 'OpenSans',
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              widget.jenisTransaksi == 'piutang'
                                  ? 'Belum Dibayar'
                                  : 'Belum Terbayar',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.black54,
                                fontFamily: 'OpenSans 1',
                              ),
                            ),
                            Text(
                              'Rp. ${_formatCurrency(remainingAmount)}',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: remainingAmount > 0
                                    ? Colors.red
                                    : Colors.green,
                                fontFamily: 'OpenSans',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),

                    // Progress bar with shadow
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.4),
                            blurRadius: 1,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      child: LinearPercentIndicator(
                        padding: EdgeInsets.zero,
                        lineHeight: 30.h,
                        percent: currentProgressPercentage,
                        backgroundColor: Colors.grey[200],
                        progressColor: Color(0xFF03346E),
                        barRadius: const Radius.circular(14),
                        animation: true,
                        animationDuration: 500,
                      ),
                    ),

                    SizedBox(height: 12.h),

                    // Progress percentage and total
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Progress: ${(currentProgressPercentage * 100).toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.orange,
                            fontFamily: 'OpenSans',
                          ),
                        ),
                        Text(
                          'Total Rp. ${_formatCurrency(widget.totalSaldo)}',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.black87,
                            fontFamily: 'OpenSans',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              SizedBox(height: 24.h),

              Container(
                width: double.infinity,
                padding: EdgeInsets.all(20.r),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey, width: 0.3),
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Input Jumlah
                    Text(
                      'Jumlah Pembayaran',
                      style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.black87,
                          fontFamily: 'OpenSans'),
                    ),
                    SizedBox(height: 20.h),
                    TextField(
                      controller: _jumlahController,
                      keyboardType: TextInputType.number,
                      style: TextStyle(
                        fontSize: 16.sp,
                        color: const Color.fromARGB(221, 63, 63, 63),
                      ),
                      decoration: InputDecoration(
                        hintText: 'Masukkan jumlah pembayaran',
                        hintStyle: TextStyle(
                          color: Colors.grey[400],
                          fontFamily: 'OpenSans 2',
                          fontSize: 14.sp,
                        ),
                        filled: true,
                        fillColor: Color(0xFFF5F5F5),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(
                            color: Colors.grey[400]!,
                            width: 0.5,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(
                            color: Colors.grey[350]!,
                            width: 0.8,
                          ),
                        ),
                        contentPadding: EdgeInsets.all(16.r),
                      ),
                      onChanged: (value) {
                        // Format angka dengan titik pemisah ribuan
                        String formatted = value.replaceAll('.', '');
                        if (formatted.isNotEmpty) {
                          double amount = double.tryParse(formatted) ?? 0;
                          String formattedAmount = _formatCurrency(amount);

                          _jumlahController.value = TextEditingValue(
                            text: formattedAmount,
                            selection: TextSelection.collapsed(
                              offset: formattedAmount.length,
                            ),
                          );

                          if (amount > remainingAmount) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'Jumlah maksimal: Rp ${_formatCurrency(remainingAmount)}'),
                                backgroundColor: Colors.orange,
                                duration: Duration(seconds: 2),
                              ),
                            );
                            _jumlahController.text =
                                _formatCurrency(remainingAmount);
                            _jumlahController.selection =
                                TextSelection.fromPosition(
                              TextPosition(
                                  offset: _jumlahController.text.length),
                            );
                          }
                        }
                      },
                    ),

                    SizedBox(height: 20.h),

                    // Tanggal dan Waktu
                    Row(
                      children: [
                        // Tanggal
                        Expanded(
                          flex: 2,
                          child: GestureDetector(
                            onTap: _selectDate,
                            child: Container(
                              padding: EdgeInsets.all(16.r),
                              decoration: BoxDecoration(
                                border:
                                    Border.all(color: Colors.grey, width: 0.3),
                                color: Color(0xFFF5F5F5),
                                borderRadius: BorderRadius.circular(8.r),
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
                                      _formatDate(selectedDate),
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
                          flex: 1,
                          child: GestureDetector(
                            onTap: _selectTime,
                            child: Container(
                              padding: EdgeInsets.all(16.r),
                              decoration: BoxDecoration(
                                border:
                                    Border.all(color: Colors.grey, width: 0.3),
                                color: Color(0xFFF5F5F5),
                                borderRadius: BorderRadius.circular(8.r),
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
                                    _formatTime(selectedTime),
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

                    SizedBox(height: 20.h),

                    // Tombol Simpan
                    ElevatedButton(
                      onPressed: isSubmitting ? null : _simpanPembayaran,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF1E3A8A),
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.all(13.r),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: SizedBox(
                        height: 20.h,
                        child: Center(
                          child: isSubmitting
                              ? SizedBox(
                                  width: 20.w,
                                  height: 20.h,
                                  child: CircularProgressIndicator(
                                      color: Colors.white))
                              : Text(
                                  'Simpan Pembayaran',
                                  style: TextStyle(
                                      fontSize: 15.sp, fontFamily: 'OpenSans'),
                                ),
                        ),
                      ),
                    )
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
