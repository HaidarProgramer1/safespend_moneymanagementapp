import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:safespend/UTAMA/ANALISIS/piechart/filterpie.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/LOGIN/user_helper.dart';
class DetailPie extends StatefulWidget {
  const DetailPie({super.key});

  @override
  State<DetailPie> createState() => _DetailPieState();
}

class _DetailPieState extends State<DetailPie> {
  // Filter variables
  String filterType = 'Bulanan';
  List<String>? selectedKategoriNames;
  DateTime? selectedDate;
  DateTime? startDateRange;
  DateTime? endDateRange;
  String? searchQuery;
  String? selectedCategory;
  String? selectedType;
  // Current display date
  DateTime currentDisplayDate = DateTime.now();

  // Data variables
  List<Map<String, dynamic>> transactions = [];
  List<Map<String, dynamic>> kategoriList = [];
  bool isLoading = true;

  // Totals
  double totalPemasukan = 0;
  double totalPengeluaran = 0;

  @override
  void initState() {
    super.initState();
    _loadKategoriList();
    _loadTransactions();
  }

  Future<void> _loadKategoriList() async {
    try {
      final effectiveUid = await UserHelper.getEffectiveUserUid();
      if (effectiveUid != true) {
        final querySnapshot = await FirebaseFirestore.instance
            .collection('kategori')
            .where('user_id', isEqualTo: effectiveUid)
            .get();

        setState(() {
          kategoriList = querySnapshot.docs.map((doc) {
            final data = doc.data();
            data['id'] = doc.id;
            return data;
          }).toList();
        });
      }
    } catch (e) {
      print('Error loading kategori: $e');
    }
  }

  List<Map<String, dynamic>> _getCategoryTransactions(
      String categoryName, String type) {
    return transactions.where((transaction) {
      final kategori = transaction['kategori'] as Map<String, dynamic>?;
      final kategoriNama = kategori?['nama'] as String? ?? 'Lainnya';
      return transaction['type'] == type && kategoriNama == categoryName;
    }).toList();
  }

  Future<void> _loadTransactions() async {
    setState(() {
      isLoading = true;
    });

    try {
      final effectiveUid = await UserHelper.getEffectiveUserUid();
      if (effectiveUid == true) return;

      Query query = FirebaseFirestore.instance
          .collection('transactions')
          .where('user_id', isEqualTo: effectiveUid);

  

      DateTime? startDate;
      DateTime? endDate;

      switch (filterType) {
        case 'Harian':
          startDate = DateTime(currentDisplayDate.year,
              currentDisplayDate.month, currentDisplayDate.day);
          endDate = startDate.add(const Duration(days: 1));
          break;
        case 'Bulanan':
          startDate =
              DateTime(currentDisplayDate.year, currentDisplayDate.month, 1);
          endDate = DateTime(
              currentDisplayDate.year, currentDisplayDate.month + 1, 1);
          break;
        case 'Tahunan':
          startDate = DateTime(currentDisplayDate.year, 1, 1);
          endDate = DateTime(currentDisplayDate.year + 1, 1, 1);
          break;
        case 'Kalender':
          if (selectedDate != null) {
            startDate = DateTime(
                selectedDate!.year, selectedDate!.month, selectedDate!.day);
            endDate = startDate.add(const Duration(days: 1));
          }
          break;
        case 'Range':
          startDate = startDateRange;
          endDate = endDateRange?.add(const Duration(days: 1));
          break;
      }

      if (startDate != null) {
        query = query.where('waktu',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startDate));
      }
      if (endDate != null) {
        query = query.where('waktu', isLessThan: Timestamp.fromDate(endDate));
      }

      final querySnapshot = await query.get();

      List<Map<String, dynamic>> allTransactions =
          querySnapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();

      // Apply category filter
      if (selectedKategoriNames != null && selectedKategoriNames!.isNotEmpty) {
        allTransactions = allTransactions.where((transaction) {
          final kategori = transaction['kategori'] as Map<String, dynamic>?;
          final kategoriNama = kategori?['nama'] as String?;
          return selectedKategoriNames!.contains(kategoriNama);
        }).toList();
      }

      // Apply search filter
      if (searchQuery != null && searchQuery!.isNotEmpty) {
        allTransactions = allTransactions.where((transaction) {
          final catatan =
              transaction['catatan']?.toString().toLowerCase() ?? '';
          final kategoriNama =
              (transaction['kategori'] as Map<String, dynamic>?)?['nama']
                      ?.toString()
                      .toLowerCase() ??
                  '';
          return catatan.contains(searchQuery!.toLowerCase()) ||
              kategoriNama.contains(searchQuery!.toLowerCase());
        }).toList();
      }

      // Calculate totals
      double pemasukan = 0;
      double pengeluaran = 0;

      for (var transaction in allTransactions) {
        final jumlah = (transaction['jumlah'] ?? 0).toDouble();
        final type = transaction['type'] as String? ?? '';

        if (type == 'pemasukan') {
          pemasukan += jumlah;
        } else if (type == 'pengeluaran') {
          pengeluaran += jumlah;
        }
      }

      setState(() {
        transactions = allTransactions;
        totalPemasukan = pemasukan;
        totalPengeluaran = pengeluaran;
        isLoading = false;
      });
    } catch (e) {
      print('Error loading transactions: $e');
      setState(() {
        isLoading = false;
      });
    }
  }

  void _navigateDate(bool isNext) {
    setState(() {
      switch (filterType) {
        case 'Harian':
          currentDisplayDate = isNext
              ? currentDisplayDate.add(const Duration(days: 1))
              : currentDisplayDate.subtract(const Duration(days: 1));
          break;
        case 'Bulanan':
          currentDisplayDate = isNext
              ? DateTime(
                  currentDisplayDate.year, currentDisplayDate.month + 1, 1)
              : DateTime(
                  currentDisplayDate.year, currentDisplayDate.month - 1, 1);
          break;
        case 'Tahunan':
          currentDisplayDate = isNext
              ? DateTime(currentDisplayDate.year + 1, 1, 1)
              : DateTime(currentDisplayDate.year - 1, 1, 1);
          break;
      }
    });
    _loadTransactions();
  }

  String _getDisplayTitle() {
    switch (filterType) {
      case 'Harian':
        return DateFormat('dd MMMM yyyy', 'id_ID').format(currentDisplayDate);
      case 'Bulanan':
        return DateFormat('MMMM yyyy', 'id_ID').format(currentDisplayDate);
      case 'Tahunan':
        return DateFormat('yyyy').format(currentDisplayDate);
      case 'Kalender':
        return selectedDate != null
            ? DateFormat('dd MMMM yyyy', 'id_ID').format(selectedDate!)
            : 'Pilih Tanggal';
      case 'Range':
        if (startDateRange != null && endDateRange != null) {
          return '${DateFormat('dd/MM/yyyy').format(startDateRange!)} - ${DateFormat('dd/MM/yyyy').format(endDateRange!)}';
        }
        return 'Pilih Rentang';
      default:
        return 'Semua Data';
    }
  }

  Color _getCategoryColor(String categoryName) {
    // Find the category in the kategoriList to get its color
    final category = kategoriList.firstWhere(
      (kategori) => kategori['nama'] == categoryName,
      orElse: () => {},
    );

    if (category.isNotEmpty && category['color'] != null) {
      return getColorFromString(category['color']);
    }

    // Fallback to default colors if category not found
    final defaultColors = [
      Colors.red,
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.pink,
      Colors.teal,
      Colors.amber,
      Colors.indigo,
      Colors.cyan,
    ];

    return defaultColors[categoryName.hashCode % defaultColors.length];
  }

  List<PieChartSectionData> _getPieChartSections(String type) {
    final filteredTransactions =
        transactions.where((t) => t['type'] == type).toList();

    // Group by category
    Map<String, double> categoryTotals = {};
    Map<String, Map<String, dynamic>> categoryInfo = {};

    for (var transaction in filteredTransactions) {
      final kategori = transaction['kategori'] as Map<String, dynamic>?;
      final kategoriNama = kategori?['nama'] as String? ?? 'Lainnya';
      final jumlah = (transaction['jumlah'] ?? 0).toDouble();

      categoryTotals[kategoriNama] =
          (categoryTotals[kategoriNama] ?? 0) + jumlah;
      if (kategori != null) {
        categoryInfo[kategoriNama] = kategori;
      }
    }

    if (categoryTotals.isEmpty) {
      return [];
    }

    final total = categoryTotals.values.fold(0.0, (sum, value) => sum + value);

    return categoryTotals.entries.map((entry) {
      final percentage = (entry.value / total * 100);
      final color = _getCategoryColor(entry.key);
      final isSelected = selectedCategory == entry.key && selectedType == type;

      return PieChartSectionData(
        color: color,
        value: entry.value,
        title: '${percentage.toStringAsFixed(0)}%',
        radius: isSelected ? 65 : 55, // Perbesar radius jika dipilih
        titleStyle:   TextStyle(
          fontSize: 12.sp,
          color: Colors.white,
        ),
      );
    }).toList();
  }

  List<MapEntry<String, double>> _getCategoryData(String type) {
    final filteredTransactions =
        transactions.where((t) => t['type'] == type).toList();

    Map<String, double> categoryTotals = {};

    for (var transaction in filteredTransactions) {
      final kategori = transaction['kategori'] as Map<String, dynamic>?;
      final kategoriNama = kategori?['nama'] as String? ?? 'Lainnya';
      final jumlah = (transaction['jumlah'] ?? 0).toDouble();

      categoryTotals[kategoriNama] =
          (categoryTotals[kategoriNama] ?? 0) + jumlah;
    }

    return categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
  }

  Color getColorFromString(dynamic colorValue) {
    if (colorValue == null) return Colors.grey;

    if (colorValue is int) {
      return Color(colorValue);
    } else if (colorValue is String) {
      try {
        return Color(int.parse(colorValue));
      } catch (e) {
        return Colors.grey;
      }
    }

    return Colors.grey;
  }

  IconData getIconFromName(String name) {
    final icon = iconMap[name];
    return icon ?? FontAwesomeIcons.circle;
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Filterpie(
        kategoriList: kategoriList,
        filterType: filterType,
        selectedKategoriNames: selectedKategoriNames,
        selectedDate: selectedDate,
        startDateRange: startDateRange,
        endDateRange: endDateRange,
        searchQuery: searchQuery,
        onFilterChanged: (newFilterType, newSelectedKategori, newSelectedDate,
            newStartDate, newEndDate, newSearchQuery) {
          setState(() {
            filterType = newFilterType;
            selectedKategoriNames = newSelectedKategori;
            selectedDate = newSelectedDate;
            startDateRange = newStartDate;
            endDateRange = newEndDate;
            searchQuery = newSearchQuery;

            // Update current display date based on new filter
            if (newFilterType == 'Kalender' && newSelectedDate != null) {
              currentDisplayDate = newSelectedDate;
            } else if (newFilterType == 'Range' && newStartDate != null) {
              currentDisplayDate = newStartDate;
            }
          });
          _loadTransactions();
        },
      ),
    );
  }

  Widget _buildPieChartContainer(String title, String type) {
    final sections = _getPieChartSections(type);
    final categoryData = _getCategoryData(type);

    if (sections.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
        ),
      );
    }

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: 'OpenSans',
              fontSize: 16.sp,
            ),
          ),
          SizedBox(height: 10.h),
          Divider(height: 1.h, thickness: 1, color: Colors.black12),
          SizedBox(height: 10.h),
          Row(
            children: [
              // Pie Chart
              Expanded(
                flex: 3,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      height: 160.h,
                      child: PieChart(
                        PieChartData(
                          sections: sections,
                          sectionsSpace: 1,
                          centerSpaceRadius: 8,  
                        ),
                      ),
                    ),
              
                  ],
                ),
              ),

              // Legend  
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: categoryData.map((entry) {
                    final color = _getCategoryColor(entry.key);
                    final isSelected =
                        selectedCategory == entry.key && selectedType == type;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (selectedCategory == entry.key &&
                              selectedType == type) {
                            // Jika kategori yang sama diklik lagi, hilangkan seleksi
                            selectedCategory = null;
                            selectedType = null;
                          } else {
                            // Pilih kategori baru
                            selectedCategory = entry.key;
                            selectedType = type;
                          }
                        });
                      },
                      child: Container(
                        padding: EdgeInsets.all(2.r),
                        decoration: isSelected
                            ? BoxDecoration(
                                color: Colors.grey.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                    color: Colors.grey.withOpacity(0.3)),
                              )
                            : null,
                        child: Row(
                          children: [
                            SizedBox(width: 5.w),
                            Container(
                              width: 12.w,
                              height: 12.h,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.rectangle,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.key,
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      fontFamily: 'OpenSans 2',
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (isSelected)
                                    Text(
                                      'Rp ${NumberFormat('#,##0', 'id_ID').format(entry.value)}',
                                      style: TextStyle(
                                        fontSize: 10.sp,
                                        color: type == 'pemasukan'
                                            ? Colors.green
                                            : Colors.red,
                                        fontFamily: 'Lato',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Color(0xFF021526),
        elevation: 4,
        shadowColor: Colors.black.withOpacity(0.7),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Detail Laporan',
          style: TextStyle(
            color: Colors.white,
            fontFamily: 'OpenSans',
            fontSize: 20.sp,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month_rounded, color: Colors.white),
            onPressed: _showFilterBottomSheet,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Navigation header
                Container(
                  color: Colors.white,
                  padding: EdgeInsets.all(13.r),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => _navigateDate(false),
                      ),
                      Text(
                        _getDisplayTitle(),
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontFamily: 'OpenSans',
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () => _navigateDate(true),
                      ),
                    ],
                  ),
                ),

                // Summary container
                Container(
                  margin: EdgeInsets.symmetric(horizontal: 16.w),
                  padding: EdgeInsets.all(16.r),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[300]!),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.1),
                        spreadRadius: 1,
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Pemasukan:',
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontFamily: 'OpenSans 1',
                            ),
                          ),
                          Text(
                            'Rp ${NumberFormat('#,##0', 'id_ID').format(totalPemasukan)}',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.green,
                              fontFamily: 'Lato',
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Pengeluaran:',
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontFamily: 'OpenSans 1',
                            ),
                          ),
                          Text(
                            'Rp ${NumberFormat('#,##0', 'id_ID').format(totalPengeluaran)}',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.red,
                              fontFamily: 'Lato',
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      Divider(height: 1.h, thickness: 1, color: Colors.grey),
                      SizedBox(height: 8.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total:',
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontFamily: 'OpenSans 1',
                            ),
                          ),
                          Text(
                            'Rp ${NumberFormat('#,##0', 'id_ID').format(totalPemasukan - totalPengeluaran)}',
                            style: TextStyle(
                              fontSize: 15.sp,
                              color: (totalPemasukan - totalPengeluaran) >= 0
                                  ? Colors.green
                                  : Colors.red,
                              fontFamily: 'Lato',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        _buildPieChartContainer('Pemasukan', 'pemasukan'),
                        _buildPieChartContainer('Pengeluaran', 'pengeluaran'),
                        SizedBox(height: 20.h),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
