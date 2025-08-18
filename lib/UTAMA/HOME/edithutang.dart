import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:safespend/Tanggal/kalender.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/Tanggal/formatdate.dart';
import 'package:safespend/cekinternet.dart';

class EditHutang extends StatefulWidget {
  final String documentId;
  final String jenisTransaksi;

  const EditHutang({
    Key? key,
    required this.documentId,
    required this.jenisTransaksi,
  }) : super(key: key);

  @override
  State<EditHutang> createState() => _EditHutangState();
}

class _EditHutangState extends State<EditHutang> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _jumlahController = TextEditingController();
  final TextEditingController _catatanController = TextEditingController();

  // Date and time variables
  DateTime? _tanggalHutang;
  TimeOfDay? _waktuHutang;
  DateTime? _tanggalJatuhTempo;
  TimeOfDay? _waktuJatuhTempo;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadTransactionData();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _jumlahController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  String _formatCurrency(double amount) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: '',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  Future<void> _loadTransactionData() async {
    try {
      DocumentSnapshot doc = await _firestore
          .collection(widget.jenisTransaksi)
          .doc(widget.documentId)
          .get();

      if (doc.exists) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

        setState(() {
          _namaController.text = data['nama'] ?? '';

          double jumlah = (data['jumlah'] ?? 0).toDouble();
          _jumlahController.text = _formatCurrency(jumlah);
          _catatanController.text = data['catatan'] ?? '';

          if (data['tanggal_awal'] != null) {
            DateTime tanggalAwal;
            if (data['tanggal_awal'] is Timestamp) {
              tanggalAwal = (data['tanggal_awal'] as Timestamp).toDate();
            } else {
              tanggalAwal = DateTime.parse(data['tanggal_awal']);
            }
            _tanggalHutang =
                DateTime(tanggalAwal.year, tanggalAwal.month, tanggalAwal.day);
            _waktuHutang =
                TimeOfDay(hour: tanggalAwal.hour, minute: tanggalAwal.minute);
          }

          if (data['tanggal_akhir'] != null) {
            DateTime tanggalAkhir;
            if (data['tanggal_akhir'] is Timestamp) {
              tanggalAkhir = (data['tanggal_akhir'] as Timestamp).toDate();
            } else {
              tanggalAkhir = DateTime.parse(data['tanggal_akhir']);
            }
            _tanggalJatuhTempo = DateTime(
                tanggalAkhir.year, tanggalAkhir.month, tanggalAkhir.day);
            _waktuJatuhTempo =
                TimeOfDay(hour: tanggalAkhir.hour, minute: tanggalAkhir.minute);
          }
        });
      }
    } catch (e) {}
  }

  Future<void> _selectDate({required bool isStartDate}) async {
    final DateTime? picked = await Kalender(
      context: context,
      initialDate: isStartDate
          ? (_tanggalHutang ?? DateTime.now())
          : (_tanggalJatuhTempo ?? DateTime.now()),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _tanggalHutang = picked;
        } else {
          _tanggalJatuhTempo = picked;
        }
      });
    }
  }

  Future<void> _selectTime({required bool isStartTime}) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isStartTime
          ? (_waktuHutang ?? TimeOfDay.now())
          : (_waktuJatuhTempo ?? TimeOfDay.now()),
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
        if (isStartTime) {
          _waktuHutang = picked;
        } else {
          _waktuJatuhTempo = picked;
        }
      });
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
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_tanggalHutang == null || _waktuHutang == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harap pilih tanggal dan waktu hutang')),
      );
      return;
    }

    if (_tanggalJatuhTempo == null || _waktuJatuhTempo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Harap pilih tanggal dan waktu jatuh tempo')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      double jumlah =
          double.tryParse(_jumlahController.text.replaceAll('.', '')) ?? 0;

      DateTime tanggalAwalFull = DateTime(
        _tanggalHutang!.year,
        _tanggalHutang!.month,
        _tanggalHutang!.day,
        _waktuHutang!.hour,
        _waktuHutang!.minute,
      );

      DateTime tanggalAkhirFull = DateTime(
        _tanggalJatuhTempo!.year,
        _tanggalJatuhTempo!.month,
        _tanggalJatuhTempo!.day,
        _waktuJatuhTempo!.hour,
        _waktuJatuhTempo!.minute,
      );

      await _firestore
          .collection(widget.jenisTransaksi)
          .doc(widget.documentId)
          .update({
        'nama': _namaController.text.trim(),
        'jumlah': jumlah.toInt(),
        'catatan': _catatanController.text.trim(),
        'tanggal_awal': Timestamp.fromDate(tanggalAwalFull),
        'tanggal_akhir': Timestamp.fromDate(tanggalAkhirFull),
        'updated_at': Timestamp.now(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data berhasil diperbarui'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.of(context).pop(true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error menyimpan data: $e')),
      );
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Scaffold(
          backgroundColor: Colors.grey[50],
          appBar: AppBar(
            backgroundColor: const Color(0xFF021526),
            elevation: 0,
            leading: IconButton(
              icon: Icon(Icons.arrow_back, color: Colors.white, size: 24.sp),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(
              'Edit ${widget.jenisTransaksi == 'hutang' ? 'Hutang' : 'Piutang'}',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20.sp,
                fontFamily: 'OpenSans',
              ),
            ),
            centerTitle: true,
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(18.r),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(20.r),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey, width: 0.3),
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.1),
                          spreadRadius: 1,
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Nama Field
                          Text(
                            'Nama',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.black87,
                              fontFamily: 'OpenSans',
                            ),
                          ),
                          SizedBox(height: 10.h),
                          TextFormField(
                            controller: _namaController,
                            decoration: InputDecoration(
                              hintText: 'Nama',
                              hintStyle: TextStyle(
                                color: Colors.grey[400],
                              ),
                              filled: true,
                              fillColor: Colors.grey[100],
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
                                  color: Colors.grey[700]!,
                                  width: 0.8,
                                ),
                              ),
                              contentPadding: EdgeInsets.all(15.r),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Nama harus diisi';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: 20.h),
                          Text(
                            'Jumlah',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.black87,
                              fontFamily: 'OpenSans',
                            ),
                          ),
                          SizedBox(height: 10.h),

                          TextFormField(
                            controller: _jumlahController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              hintText: '0',
                              hintStyle: TextStyle(
                                color: Colors.grey[400],
                              ),
                              filled: true,
                              fillColor: Colors.grey[100],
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
                                  color: Colors.grey[700]!,
                                  width: 0.8,
                                ),
                              ),
                              contentPadding: EdgeInsets.all(15.r),
                            ),
                            onChanged: (value) {
                              // Format angka dengan titik pemisah ribuan (same as BayarHutang)
                              String formatted = value.replaceAll('.', '');
                              if (formatted.isNotEmpty) {
                                double amount = double.tryParse(formatted) ?? 0;
                                String formattedAmount =
                                    _formatCurrency(amount);

                                _jumlahController.value = TextEditingValue(
                                  text: formattedAmount,
                                  selection: TextSelection.collapsed(
                                    offset: formattedAmount.length,
                                  ),
                                );
                              }
                            },
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Jumlah harus diisi';
                              }
                              double? amount =
                                  double.tryParse(value.replaceAll('.', ''));
                              if (amount == null || amount <= 0) {
                                return 'Jumlah harus berupa angka positif';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: 20.h),

                          // Catatan Field
                          Text(
                            'Catatan',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.black87,
                              fontFamily: 'OpenSans',
                            ),
                          ),
                          SizedBox(height: 10.h),

                          TextFormField(
                            controller: _catatanController,
                            maxLines: 3,
                            decoration: InputDecoration(
                              hintText: 'catatan',
                              hintStyle: TextStyle(
                                color: Colors.grey[400],
                                fontFamily: 'Roboto',
                              ),
                              filled: true,
                              fillColor: Colors.grey[100],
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
                                  color: Colors.grey[700]!,
                                  width: 0.8,
                                ),
                              ),
                              contentPadding: EdgeInsets.all(15.r),
                            ),
                          ),
                          SizedBox(height: 20.h),

                          // Tanggal Hutang (Updated design same as BayarHutang)
                          Text(
                            'Tanggal Hutang',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.black87,
                              fontFamily: 'OpenSans',
                            ),
                          ),
                          SizedBox(height: 10.h),

                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: GestureDetector(
                                  onTap: () => _selectDate(isStartDate: true),
                                  child: Container(
                                    padding: EdgeInsets.all(15.r),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                          color: Colors.grey, width: 0.3),
                                      color: Color(0xFFF5F5F5),
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.calendar_today,
                                            color: Colors.grey[600],
                                            size: 20.sp),
                                        SizedBox(width: 8.w),
                                        Expanded(
                                          child: Text(
                                            _tanggalHutang != null
                                                ? formatDate(_tanggalHutang!)
                                                : 'Pilih Tanggal',
                                            style: TextStyle(
                                              fontSize: 14.sp,
                                              color: _tanggalHutang != null
                                                  ? Colors.black87
                                                  : Colors.grey[600],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                flex: 1,
                                child: GestureDetector(
                                  onTap: () => _selectTime(isStartTime: true),
                                  child: Container(
                                    padding: EdgeInsets.all(15.r),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                          color: Colors.grey, width: 0.3),
                                      color: Color(0xFFF5F5F5),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.access_time,
                                            color: Colors.grey[600],
                                            size: 20.sp),
                                        SizedBox(width: 8.w),
                                        Text(
                                          _waktuHutang != null
                                              ? formatTimeOfDay(_waktuHutang!)
                                              : '12:00',
                                          style: TextStyle(
                                            fontSize: 14.sp,
                                            color: _waktuHutang != null
                                                ? Colors.black87
                                                : Colors.grey[600],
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

                          // Jatuh Tempo (Updated design same as BayarHutang)
                          Text(
                            'Jatuh Tempo',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.black87,
                              fontFamily: 'OpenSans',
                            ),
                          ),
                          SizedBox(height: 10.h),

                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: GestureDetector(
                                  onTap: () => _selectDate(isStartDate: false),
                                  child: Container(
                                    padding: EdgeInsets.all(15.r),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                          color: Colors.grey, width: 0.3),
                                      color: Color(0xFFF5F5F5),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.calendar_today,
                                            color: Colors.grey[600],
                                            size: 20.sp),
                                        SizedBox(width: 8.w),
                                        Expanded(
                                          child: Text(
                                            _tanggalJatuhTempo != null
                                                ? formatDate(
                                                    _tanggalJatuhTempo!)
                                                : 'Pilih Tanggal',
                                            style: TextStyle(
                                              fontSize: 14.sp,
                                              color: _tanggalJatuhTempo != null
                                                  ? Colors.black87
                                                  : Colors.grey[600],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                flex: 1,
                                child: GestureDetector(
                                  onTap: () => _selectTime(isStartTime: false),
                                  child: Container(
                                    padding: EdgeInsets.all(15.r),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                          color: Colors.grey, width: 0.3),
                                      color: Color(0xFFF5F5F5),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.access_time,
                                            color: Colors.grey[600],
                                            size: 20.sp),
                                        SizedBox(width: 8.w),
                                        Text(
                                          _waktuJatuhTempo != null
                                              ? formatTimeOfDay(
                                                  _waktuJatuhTempo!)
                                              : '12:00',
                                          style: TextStyle(
                                            fontSize: 14.sp,
                                            color: _waktuJatuhTempo != null
                                                ? Colors.black87
                                                : Colors.grey[600],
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
                      ),
                    ),
                  ),
                ),
              ),

              // Save Button
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.3),
                      spreadRadius: 1,
                      blurRadius: 10,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                padding: EdgeInsets.only(
                  left: 14.w,
                  right: 14.w,
                  top: 16.h,
                  bottom: MediaQuery.of(context).padding.bottom + 16.h,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 50.h,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveTransaction,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF03346E),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'Simpan',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontFamily: 'OpenSans',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
