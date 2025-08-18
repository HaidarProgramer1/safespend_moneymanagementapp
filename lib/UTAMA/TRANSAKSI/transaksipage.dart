import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:safespend/UTAMA/PROFILE/CreateKategori/icon_map.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:safespend/UTAMA/TRANSAKSI/detailtransaksi.dart';
import 'package:safespend/UTAMA/TRANSAKSI/transaksifilter.dart';
import 'package:safespend/UTAMA/HOME/detailhutang.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safespend/LOGIN/user_helper.dart'; // Import UserHelper

class TransaksiPage extends StatefulWidget {
  const TransaksiPage({Key? key}) : super(key: key);

  @override
  State<TransaksiPage> createState() => _TransaksiPageState();
}

class _TransaksiPageState extends State<TransaksiPage> {
  String? _tappedItemId;

  final ScrollController _scrollController = ScrollController();
  final currencyFormatter =
      NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  List<Map<String, dynamic>> debtTransactions = [];
  List<Map<String, dynamic>> creditTransactions = [];
  List<Map<String, dynamic>> allCombinedTransactions = [];
  List<DocumentSnapshot> transactions = [];
  Map<String, List<dynamic>> groupedTransactions = {};
  bool isLoading = false;
  bool isRefreshing = false;
  bool hasMore = true;
  bool filterHutang = false;
  bool filterPiutang = false;
  bool filterUsed = false; // penanda bahwa user sudah melakukan filter

  int pageSize = 10;

  // Pagination variables
  int currentPage = 1;
  int totalPages = 1;

  // Filter variables
  String filterType = 'Bulanan';
  List<String>? selectedKategoriNames;
  DateTime? selectedDate;
  DateTime? startDate;
  DateTime? endDate;
  String? searchQuery;
  List<Map<String, dynamic>> kategoriList = [];

  double totalPemasukan = 0;
  double totalPengeluaran = 0;

  late DateTime currentDate;
  bool _isDateFormattingInitialized = false;
  String? _effectiveUserUid; // Cache untuk effective user UID

  @override
  void initState() {
    super.initState();
    currentDate = DateTime.now();
    _scrollController.addListener(_scrollListener);
    _initializeData();
  }

  IconData getIconFromName(String name) {
    final icon = iconMap[name];
    if (icon == null) {
      return FontAwesomeIcons.circle;
    }
    return icon;
  }

  void _initializeData() async {
    await initializeDateFormatting('id_ID', null);
    await Future.delayed(const Duration(milliseconds: 500));

    // Initialize effective user UID
    _effectiveUserUid = await UserHelper.getEffectiveUserUid();

    await _fetchKategoriList();
    setState(() => _isDateFormattingInitialized = true);
    await fetchAllTransactions();
  }

  Future<void> _fetchKategoriList() async {
    // Gunakan UserHelper untuk mendapatkan effective user UID
    final effectiveUid =
        _effectiveUserUid ?? await UserHelper.getEffectiveUserUid();
    if (effectiveUid.isEmpty) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('kategori')
          .where('user_id', isEqualTo: effectiveUid)
          .get();

      setState(() {
        kategoriList = snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'nama': data['nama'] ?? '',
            'icon': data['icon'] ?? 'circle',
            'color': data['color'] ?? '4278190080',
            'type': data['type'] ?? '',
          };
        }).toList();
      });
    } catch (e) {
      print('Error fetching kategori list: $e');
    }
  }

  void _scrollListener() {
    if (_scrollController.position.pixels ==
            _scrollController.position.maxScrollExtent &&
        !isLoading &&
        hasMore) {
      if (transactions.length > 0) {
        _loadMoreData();
      }
    }
  }

  String getDisplayPeriod() {
    if (startDate != null && endDate != null) {
      return '${DateFormat('d MMM', 'id_ID').format(startDate!)} - ${DateFormat('d MMM yyyy', 'id_ID').format(endDate!)}';
    } else if (selectedDate != null) {
      return DateFormat('d MMMM yyyy', 'id_ID').format(selectedDate!);
    } else if (filterType == 'Harian') {
      return DateFormat('d MMMM yyyy', 'id_ID').format(currentDate);
    } else if (filterType == 'Bulanan') {
      return DateFormat('MMMM yyyy', 'id_ID').format(currentDate);
    } else if (filterType == 'Tahunan') {
      return DateFormat('yyyy', 'id_ID').format(currentDate);
    } else if (filterType == 'Semua') {
      return 'Semua Transaksi';
    }
    return '';
  }

  void navigateToPrevious() {
    if (filterType == 'Semua' || selectedDate != null || startDate != null)
      return;

    setState(() {
      if (filterType == 'Harian') {
        currentDate = currentDate.subtract(const Duration(days: 1));
      } else if (filterType == 'Bulanan') {
        currentDate = DateTime(currentDate.year, currentDate.month - 1, 1);
      } else if (filterType == 'Tahunan') {
        currentDate = DateTime(currentDate.year - 1);
      }
      _resetData();
    });
    fetchAllTransactions();
  }

  void navigateToNext() {
    if (filterType == 'Semua' || selectedDate != null || startDate != null)
      return;

    setState(() {
      if (filterType == 'Harian') {
        currentDate = currentDate.add(const Duration(days: 1));
      } else if (filterType == 'Bulanan') {
        currentDate = DateTime(currentDate.year, currentDate.month + 1, 1);
      } else if (filterType == 'Tahunan') {
        currentDate = DateTime(currentDate.year + 1);
      }
      _resetData();
    });
    fetchAllTransactions();
  }

  void _resetData() {
    transactions.clear();
    groupedTransactions.clear();
    totalPemasukan = 0;
    totalPengeluaran = 0;
    currentPage = 1;
    hasMore = true;
    totalPages = 1;
  }

  Future<void> _refreshData() async {
    setState(() {
      isRefreshing = true;
      _resetData();
    });

    // Refresh effective user UID saat refresh data
    _effectiveUserUid = await UserHelper.getEffectiveUserUid();

    await fetchAllTransactions();
    setState(() {
      isRefreshing = false;
    });
  }

  void _changePageSize(int newSize) {
    setState(() {
      pageSize = newSize;
      currentPage = 1;
      _updatePaginatedTransactions();
    });
  }

  void _goToPage(int page) {
    if (page < 1 || page > totalPages) return;

    setState(() {
      currentPage = page;
      _updatePaginatedTransactions();
    });
  }

  Future<void> fetchAllTransactions() async {
    if (!mounted) return;
    print(
        'DEBUG FILTER: filterHutang=$filterHutang, filterPiutang=$filterPiutang');

    setState(() => isLoading = true);

    // Gunakan UserHelper untuk mendapatkan effective user UID
    final effectiveUid =
        _effectiveUserUid ?? await UserHelper.getEffectiveUserUid();
    if (effectiveUid.isEmpty) {
      setState(() {
        isLoading = false;
        totalPages = 0;
      });
      return;
    }

    try {
      Query transactionQuery = FirebaseFirestore.instance
          .collection('transactions')
          .where('user_id', isEqualTo: effectiveUid);
      DateTime startRange, endRange;

      if (startDate != null && endDate != null) {
        // Custom date range
        startRange = DateTime(
            startDate!.year, startDate!.month, startDate!.day, 0, 0, 0);
        endRange =
            DateTime(endDate!.year, endDate!.month, endDate!.day, 23, 59, 59);
      } else if (selectedDate != null) {
        // Single selected date
        startRange = DateTime(selectedDate!.year, selectedDate!.month,
            selectedDate!.day, 0, 0, 0);
        endRange = DateTime(selectedDate!.year, selectedDate!.month,
            selectedDate!.day, 23, 59, 59);
      } else if (filterType == 'Harian') {
        // Filter harian berdasarkan currentDate
        startRange = DateTime(
            currentDate.year, currentDate.month, currentDate.day, 0, 0, 0);
        endRange = DateTime(
            currentDate.year, currentDate.month, currentDate.day, 23, 59, 59);
      } else if (filterType == 'Bulanan') {
        // Filter bulanan berdasarkan currentDate
        startRange = DateTime(currentDate.year, currentDate.month, 1, 0, 0, 0);
        endRange =
            DateTime(currentDate.year, currentDate.month + 1, 0, 23, 59, 59);
      } else if (filterType == 'Tahunan') {
        // Filter tahunan berdasarkan currentDate
        startRange = DateTime(currentDate.year, 1, 1, 0, 0, 0);
        endRange = DateTime(currentDate.year, 12, 31, 23, 59, 59);
      } else {
        // filterType == 'Semua', tidak ada filter tanggal
        startRange = DateTime(1900, 1, 1);
        endRange = DateTime(2100, 12, 31);
      }

      if (filterType != 'Semua') {
        final start = Timestamp.fromDate(startRange);
        final end = Timestamp.fromDate(endRange);
        transactionQuery = transactionQuery
            .where('waktu', isGreaterThanOrEqualTo: start)
            .where('waktu', isLessThanOrEqualTo: end);
      }

      transactionQuery = transactionQuery.orderBy('waktu', descending: true);
      final transactionSnapshot = await transactionQuery.get();

      final debtSnapshot = await FirebaseFirestore.instance
          .collection('hutang')
          .where('user_id', isEqualTo: effectiveUid)
          .get();

      final creditSnapshot = await FirebaseFirestore.instance
          .collection('piutang')
          .where('user_id', isEqualTo: effectiveUid)
          .get();

      // ==== PERBAIKAN PROSES HUTANG DENGAN FILTER TANGGAL ====
      List<Map<String, dynamic>> debtTransactionsList = [];
      for (var doc in debtSnapshot.docs) {
        final data = doc.data();
        data['id'] = doc.id;

        // Filter create hutang berdasarkan tanggal
        final createDate = (data['tanggal_awal'] as Timestamp).toDate();
        final createDateOnly =
            DateTime(createDate.year, createDate.month, createDate.day);
        final startRangeOnly =
            DateTime(startRange.year, startRange.month, startRange.day);
        final endRangeOnly =
            DateTime(endRange.year, endRange.month, endRange.day);

        if (filterType == 'Semua' ||
            (createDateOnly
                    .isAfter(startRangeOnly.subtract(Duration(days: 1))) &&
                createDateOnly.isBefore(endRangeOnly.add(Duration(days: 1))))) {
          debtTransactionsList.add({
            'id': '${doc.id}_create',
            'type': 'hutang_create',
            'nama': data['nama'],
            'jumlah': data['jumlah'],
            'tanggal': data['tanggal_awal'],
            'catatan': data['catatan'],
            'data': data,
            'docId': doc.id,
            'bayarKey': null,
          });
        }

        // Filter pembayaran hutang berdasarkan tanggal
        data.keys.where((key) => key.startsWith('bayar')).forEach((key) {
          final bayar = data[key];
          if (bayar != null && bayar is Map && bayar['jumlah'] != null) {
            final bayarDate = (bayar['tanggal'] as Timestamp).toDate();
            final bayarDateOnly =
                DateTime(bayarDate.year, bayarDate.month, bayarDate.day);

            if (filterType == 'Semua' ||
                (bayarDateOnly
                        .isAfter(startRangeOnly.subtract(Duration(days: 1))) &&
                    bayarDateOnly
                        .isBefore(endRangeOnly.add(Duration(days: 1))))) {
              debtTransactionsList.add({
                'id': '${doc.id}_$key',
                'type': 'hutang',
                'nama': data['nama'],
                'jumlah': bayar['jumlah'],
                'tanggal': bayar['tanggal'],
                'catatan': data['catatan'],
                'data': data,
                'docId': doc.id,
                'bayarKey': key,
              });
            }
          }
        });
      }

      List<Map<String, dynamic>> creditTransactionsList = [];
      for (var doc in creditSnapshot.docs) {
        final data = doc.data();
        data['id'] = doc.id;

        // Filter create piutang berdasarkan tanggal
        final createDate = (data['tanggal_awal'] as Timestamp).toDate();
        final createDateOnly =
            DateTime(createDate.year, createDate.month, createDate.day);
        final startRangeOnly =
            DateTime(startRange.year, startRange.month, startRange.day);
        final endRangeOnly =
            DateTime(endRange.year, endRange.month, endRange.day);

        if (filterType == 'Semua' ||
            (createDateOnly
                    .isAfter(startRangeOnly.subtract(Duration(days: 1))) &&
                createDateOnly.isBefore(endRangeOnly.add(Duration(days: 1))))) {
          creditTransactionsList.add({
            'id': '${doc.id}_create',
            'type': 'piutang_create',
            'nama': data['nama'],
            'jumlah': data['jumlah'],
            'tanggal': data['tanggal_awal'],
            'catatan': data['catatan'],
            'data': data,
            'docId': doc.id,
            'bayarKey': null,
          });
        }

        // Filter pembayaran piutang berdasarkan tanggal
        data.keys.where((key) => key.startsWith('bayar')).forEach((key) {
          final bayar = data[key];
          if (bayar != null && bayar is Map && bayar['jumlah'] != null) {
            final bayarDate = (bayar['tanggal'] as Timestamp).toDate();
            final bayarDateOnly =
                DateTime(bayarDate.year, bayarDate.month, bayarDate.day);

            if (filterType == 'Semua' ||
                (bayarDateOnly
                        .isAfter(startRangeOnly.subtract(Duration(days: 1))) &&
                    bayarDateOnly
                        .isBefore(endRangeOnly.add(Duration(days: 1))))) {
              creditTransactionsList.add({
                'id': '${doc.id}_$key',
                'type': 'piutang',
                'nama': data['nama'],
                'jumlah': bayar['jumlah'],
                'tanggal': bayar['tanggal'],
                'catatan': data['catatan'],
                'data': data,
                'docId': doc.id,
                'bayarKey': key,
              });
            }
          }
        });
      }

      List<Map<String, dynamic>> combinedTransactions = [];

      for (var doc in transactionSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        combinedTransactions.add({
          'id': doc.id,
          'type': 'transaction',
          'data': data,
          'doc': doc,
          'tanggal': (data['waktu'] as Timestamp),
        });
      }

      combinedTransactions.addAll(debtTransactionsList);
      combinedTransactions.addAll(creditTransactionsList);
      List<Map<String, dynamic>> filteredTransactions = [];

      for (var transaction in combinedTransactions) {
        bool shouldInclude = true;

        if (searchQuery != null && searchQuery!.isNotEmpty) {
          String searchLower = searchQuery!.toLowerCase();
          bool matchFound = false;

          if (transaction['type'] == 'transaction') {
            final data = transaction['data'] as Map<String, dynamic>;
            final kategori = data['kategori'] as Map<String, dynamic>;
            final namaKategori =
                (kategori['nama'] ?? '').toString().toLowerCase();
            final catatan = (data['catatan'] ?? '').toString().toLowerCase();

            if (namaKategori.contains(searchLower) ||
                catatan.contains(searchLower)) {
              matchFound = true;
            }
          } else {
            final nama = (transaction['nama'] ?? '').toString().toLowerCase();
            final catatan =
                (transaction['catatan'] ?? '').toString().toLowerCase();

            if (nama.contains(searchLower) || catatan.contains(searchLower)) {
              matchFound = true;
            }
          }

          if (!matchFound) shouldInclude = false;
        }
        if (shouldInclude) {
          bool hasKategoriFilter = selectedKategoriNames != null &&
              selectedKategoriNames!.isNotEmpty;
          bool hasHutangPiutangFilter = filterHutang || filterPiutang;

          if (hasKategoriFilter || hasHutangPiutangFilter) {
            bool passKategoriFilter = false;
            bool passHutangPiutangFilter = false;

            // Cek apakah transaksi lolos filter kategori
            if (hasKategoriFilter && transaction['type'] == 'transaction') {
              final data = transaction['data'] as Map<String, dynamic>;
              final kategori = data['kategori'] as Map<String, dynamic>;
              final namaKategori = kategori['nama'] ?? '';

              if (selectedKategoriNames!.contains(namaKategori)) {
                passKategoriFilter = true;
              }
            }

            // Cek apakah transaksi lolos filter hutang/piutang
            if (hasHutangPiutangFilter) {
              bool isHutangTransaction = transaction['type'] == 'hutang' ||
                  transaction['type'] == 'hutang_create';
              bool isPiutangTransaction = transaction['type'] == 'piutang' ||
                  transaction['type'] == 'piutang_create';

              if ((isHutangTransaction && filterHutang) ||
                  (isPiutangTransaction && filterPiutang)) {
                passHutangPiutangFilter = true;
              }
            }

            // Jika hanya ada satu filter, filter tersebut harus lolos
            if (hasKategoriFilter && hasHutangPiutangFilter) {
              // Kedua filter aktif: transaksi harus lolos minimal salah satu
              shouldInclude = passKategoriFilter || passHutangPiutangFilter;
            } else if (hasKategoriFilter) {
              // Hanya filter kategori aktif
              shouldInclude = passKategoriFilter;
            } else if (hasHutangPiutangFilter) {
              // Hanya filter hutang/piutang aktif
              shouldInclude = passHutangPiutangFilter;
            }
          }
        }

        if (shouldInclude) {
          filteredTransactions.add(transaction);
        }
      }
      combinedTransactions = filteredTransactions;
      combinedTransactions.sort(
          (a, b) => b['tanggal'].toDate().compareTo(a['tanggal'].toDate()));

      allCombinedTransactions = combinedTransactions;

      setState(() {
        isLoading = false;
        totalPages = (allCombinedTransactions.length / pageSize).ceil();
        if (totalPages == 0) totalPages = 1;
        currentPage = 1;
      });

      _groupCombinedTransactions();
      _calculateCombinedTotals();
    } catch (e) {
      print('Error fetching transactions: $e');
      setState(() {
        isLoading = false;
        totalPages = 0;
      });
    }
  }

  //fungsi utama untuk menghitung transaksi berdasarkan tipe
  void _calculateCombinedTotals() {
    totalPemasukan = 0;
    totalPengeluaran = 0;
    for (var transaction in allCombinedTransactions) {
      if (transaction['type'] == 'transaction') {
        final data = transaction['data'] as Map<String, dynamic>;
        final kategori = data['kategori'] as Map<String, dynamic>;
        final jumlah = (data['jumlah'] is int)
            ? (data['jumlah'] as int).toDouble()
            : data['jumlah'].toDouble();
        final type = kategori['type'] ?? '';

        if (type == 'pemasukan') {
          totalPemasukan += jumlah;
        } else if (type == 'pengeluaran') {
          totalPengeluaran += jumlah;
        }
      } else if (transaction['type'] == 'piutang') {
        final jumlah = (transaction['jumlah'] is int)
            ? (transaction['jumlah'] as int).toDouble()
            : transaction['jumlah'].toDouble();
        totalPemasukan += jumlah;
      } else if (transaction['type'] == 'hutang') {
        final jumlah = (transaction['jumlah'] is int)
            ? (transaction['jumlah'] as int).toDouble()
            : transaction['jumlah'].toDouble();
        totalPengeluaran += jumlah;
      } else if (transaction['type'] == 'hutang_create') {
        final jumlah = (transaction['jumlah'] is int)
            ? (transaction['jumlah'] as int).toDouble()
            : transaction['jumlah'].toDouble();
        totalPemasukan += jumlah; // Create Hutang
      } else if (transaction['type'] == 'piutang_create') {
        final jumlah = (transaction['jumlah'] is int)
            ? (transaction['jumlah'] as int).toDouble()
            : transaction['jumlah'].toDouble();
        totalPengeluaran += jumlah; // Create Piutang
      }
    }
    setState(() {});
  }

  void _groupCombinedTransactions() {
    groupedTransactions.clear();

    if (allCombinedTransactions.isEmpty) {
      print('DEBUG: allCombinedTransactions is empty');
      setState(() {});
      return;
    }

    final startIndex = (currentPage - 1) * pageSize;
    final endIndex =
        (startIndex + pageSize).clamp(0, allCombinedTransactions.length);

    final paginatedTransactions =
        allCombinedTransactions.sublist(startIndex, endIndex);
    print(
        'DEBUG: Paginated transactions count: ${paginatedTransactions.length}');

    for (var transaction in paginatedTransactions) {
      final waktu = transaction['tanggal'].toDate();

      String dateKey;
      if (filterType == 'Tahunan') {
        dateKey = DateFormat('MMMM yyyy', 'id_ID').format(waktu);
      } else if (filterType == 'Bulanan') {
        dateKey = DateFormat('d MMMM yyyy', 'id_ID').format(waktu);
      } else if (filterType == 'Harian' ||
          selectedDate != null ||
          startDate != null) {
        dateKey = DateFormat('d MMMM yyyy', 'id_ID').format(waktu);
      } else {
        dateKey = DateFormat('d MMMM yyyy', 'id_ID').format(waktu);
      }

      if (!groupedTransactions.containsKey(dateKey)) {
        groupedTransactions[dateKey] = [];
      }

      groupedTransactions[dateKey]!.add(transaction);
    }

    print("Grouped Transactions:");
    groupedTransactions.forEach((key, value) {
      print('$key : ${value.length} transaksi');
    });

    setState(() {});
  }

  void _calculateTotals() {
    totalPemasukan = 0;
    totalPengeluaran = 0;

    for (var doc in transactions) {
      final data = doc.data() as Map<String, dynamic>;
      final kategori = data['kategori'] as Map<String, dynamic>;
      final jumlah = (data['jumlah'] is int)
          ? (data['jumlah'] as int).toDouble()
          : data['jumlah'].toDouble();
      final type = kategori['type'] ?? '';

      if (type == 'pemasukan') {
        totalPemasukan += jumlah;
      } else if (type == 'pengeluaran') {
        totalPengeluaran += jumlah;
      }
    }

    setState(() {});
  }

  Future<void> _loadMoreData() async {}

  void _groupTransactions() {
    groupedTransactions.clear();

    if (transactions.isEmpty) {
      setState(() {});
      return;
    }

    final startIndex = (currentPage - 1) * pageSize;
    final endIndex = (startIndex + pageSize).clamp(0, transactions.length);

    if (startIndex >= transactions.length) {
      setState(() {
        currentPage = 1;
      });
      _groupTransactions();
      return;
    }

    final paginatedTransactions = transactions.sublist(startIndex, endIndex);

    for (var doc in paginatedTransactions) {
      final data = doc.data() as Map<String, dynamic>;
      final waktu = (data['waktu'] as Timestamp).toDate();

      String dateKey;
      if (filterType == 'Tahunan') {
        // Group by month for yearly view
        dateKey = DateFormat('MMMM yyyy', 'id_ID').format(waktu);
      } else if (filterType == 'Bulanan') {
        // Group by day for monthly view
        dateKey = DateFormat('d MMMM yyyy', 'id_ID').format(waktu);
      } else if (filterType == 'Harian' ||
          selectedDate != null ||
          startDate != null) {
        // Daily view or custom date/range
        dateKey = DateFormat('d MMMM yyyy', 'id_ID').format(waktu);
      } else {
        // Default (Semua)
        dateKey = DateFormat('d MMMM yyyy', 'id_ID').format(waktu);
      }

      if (!groupedTransactions.containsKey(dateKey)) {
        groupedTransactions[dateKey] = [];
      }
      groupedTransactions[dateKey]!.add(doc);
    }

    setState(() {});
  }

  void _updatePaginatedTransactions() {
    setState(() {
      totalPages = (allCombinedTransactions.length / pageSize).ceil();
      if (totalPages == 0) totalPages = 1;

      if (currentPage > totalPages) {
        currentPage = totalPages;
      }
    });
    _groupCombinedTransactions();
  }

  String _getDayName(String dateString) {
    try {
      final parsed = DateFormat('d MMMM yyyy', 'id_ID').parse(dateString);
      return DateFormat('EEEE', 'id_ID').format(parsed);
    } catch (e) {
      return '';
    }
  }

  Color parseColor(String colorString) {
    try {
      if (colorString.startsWith('#')) {
        return Color(int.parse(colorString.replaceAll('#', '0xFF')));
      } else {
        return Color(int.parse(colorString));
      }
    } catch (e) {
      print('Error parsing color: $e');
      return Colors.grey;
    }
  }

  String _getTransactionTimeDisplay(DateTime waktu) {
    return DateFormat('HH:mm', 'id_ID').format(waktu);
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.85,
        child: TransaksiFilter(
          kategoriList: kategoriList,
          filterType: filterType,
          selectedKategoriNames: selectedKategoriNames,
          selectedDate: selectedDate,
          startDateRange: startDate,
          endDateRange: endDate,
          searchQuery: searchQuery,
          isHutangCheckedInit: filterHutang,
          isPiutangCheckedInit: filterPiutang,
          onFilterChanged: (
            newFilterType,
            newSelectedKategoriNames,
            newSelectedDate,
            newStartDate,
            newEndDate,
            newSearchQuery,
            bool newFilterHutang,
            bool newFilterPiutang,
          ) {
            setState(() {
              filterUsed = true;
              filterType = newFilterType;
              selectedKategoriNames = newSelectedKategoriNames;
              selectedDate = newSelectedDate;
              startDate = newStartDate;
              endDate = newEndDate;
              searchQuery = newSearchQuery;
              filterHutang = newFilterHutang;
              filterPiutang = newFilterPiutang;
              _resetData();
            });
            Future.delayed(Duration(milliseconds: 100), () {
              fetchAllTransactions();
            });
          },
        ),
      ),
    );
  }

  void _showSearchDialog() {
    final TextEditingController searchController =
        TextEditingController(text: searchQuery);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Cari Transaksi'),
        content: TextField(
          controller: searchController,
          decoration: const InputDecoration(
            hintText: 'Cari berdasarkan kategori atau catatan',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('BATAL'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                searchQuery = searchController.text.trim().isEmpty
                    ? null
                    : searchController.text.trim();
                _resetData();
              });
              fetchAllTransactions();
              Navigator.pop(context);
            },
            child: const Text('CARI'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    int kategoriCount = (selectedKategoriNames?.length ?? 0) +
        (filterHutang ? 1 : 0) +
        (filterPiutang ? 1 : 0);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Color(0xFF021526),
        elevation: 10,
        automaticallyImplyLeading: false,
        shadowColor: Colors.black,
        title: Text(
          'TRANSAKSI',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20.sp,
            fontFamily: 'OpenSans',
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.white),
            onPressed: _showSearchDialog,
          ),
          IconButton(
            icon: const Icon(Icons.filter_list, color: Colors.white),
            onPressed: _showFilterBottomSheet,
          ),
        ],
      ),
      body: !_isDateFormattingInitialized
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refreshData,
              child: Stack(children: [
                Column(
                  children: [
                    Container(
                      color: Colors.white10,
                      padding: EdgeInsets.all(12.r),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: Icon(Icons.chevron_left, size: 24.sp),
                            onPressed: (filterType == 'Semua' ||
                                    startDate != null ||
                                    selectedDate != null)
                                ? null
                                : navigateToPrevious,
                          ),
                          Text(
                            getDisplayPeriod(),
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontFamily: 'OpenSans',
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.chevron_right, size: 24.sp),
                            onPressed: (filterType == 'Semua' ||
                                    startDate != null ||
                                    selectedDate != null)
                                ? null
                                : navigateToNext,
                          ),
                        ],
                      ),
                    ),

                    // Filter aktif jika ada
                    if (filterUsed &&
                        ((searchQuery != null && searchQuery!.isNotEmpty) ||
                            kategoriCount > 0))
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(12.r),
                        color: Colors.blue[50],
                        child: Row(
                          children: [
                            Icon(Icons.filter_list,
                                size: 18.sp, color: Colors.blue),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: Text(
                                'Filter aktif: ' +
                                    (searchQuery != null
                                        ? '"$searchQuery"'
                                        : '') +
                                    (kategoriCount > 0
                                        ? '$kategoriCount kategori'
                                        : ''),
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: Colors.blue[800],
                                  fontFamily: 'OpenSans',
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  searchQuery = null;
                                  selectedKategoriNames = null;
                                  filterHutang = false;
                                  filterPiutang = false;
                                  filterUsed = false;
                                  _resetData();
                                });
                                fetchAllTransactions();
                              },
                              child: Icon(Icons.close,
                                  size: 18.sp, color: Colors.blue),
                            ),
                          ],
                        ),
                      ),

                    // Pemasukan, Pengeluaran, Total
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            spreadRadius: 2,
                            blurRadius: 4,
                            offset: const Offset(0, 0),
                          ),
                        ],
                      ),
                      padding: EdgeInsets.all(16.r),
                      child: Column(
                        children: [
                          _buildContainerTotal(
                              'Pemasukan', totalPemasukan, Colors.green),
                          SizedBox(height: 10.h),
                          _buildContainerTotal(
                              'Pengeluaran', -totalPengeluaran, Colors.red),
                          SizedBox(height: 5.h),
                          const Divider(),
                          SizedBox(height: 5.h),
                          _buildContainerTotal(
                            'Total',
                            totalPemasukan - totalPengeluaran,
                            totalPemasukan - totalPengeluaran >= 0
                                ? Colors.green
                                : Colors.red,
                            bold: true,
                          ),
                        ],
                      ),
                    ),

                    // Pagination Size Selector
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total: ${allCombinedTransactions.length} transaksi',
                            style: TextStyle(
                              fontFamily: 'OpenSans 2',
                              fontSize: 14.sp,
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                'Items per page: ',
                                style: TextStyle(
                                    fontFamily: 'OpenSans 2', fontSize: 14.sp),
                              ),
                              DropdownButton<int>(
                                value: pageSize,
                                items: [5, 10, 20, 30].map((int value) {
                                  return DropdownMenuItem<int>(
                                    value: value,
                                    child: Text(
                                      '$value',
                                      style: TextStyle(
                                          fontFamily: 'OpenSans 2',
                                          fontSize: 14.sp),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (int? newValue) {
                                  if (newValue != null) {
                                    _changePageSize(newValue);
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    Expanded(
                      child: isLoading
                          ? const Center(child: CircularProgressIndicator())
                          : groupedTransactions.isEmpty
                              ? _buildTransaksiKosong()
                              : ListView.builder(
                                  controller: _scrollController,
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  itemCount: groupedTransactions.length + 1,
                                  itemBuilder: (context, index) {
                                    if (index == groupedTransactions.length) {
                                      return _buildPaginationControls();
                                    }

                                    final dateKey = groupedTransactions.keys
                                        .elementAt(index);
                                    final transactionsList =
                                        groupedTransactions[dateKey]!;
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: double.infinity,
                                          color: Colors.white,
                                          padding: EdgeInsets.symmetric(
                                              horizontal: 16.w, vertical: 8.h),
                                          child: Text(
                                            TanggalPerTransaksi(dateKey),
                                            style: TextStyle(
                                              fontSize: 17.sp,
                                              fontFamily: 'OpenSans 1',
                                            ),
                                          ),
                                        ),
                                        Container(
                                          color: Colors.grey,
                                          child: filterType == 'Tahunan'
                                              ? _buildDayDetailsInYearlyView(
                                                  transactionsList)
                                              : Column(
                                                  children: transactionsList
                                                      .map((item) {
                                                    if (item['type'] ==
                                                        'transaction') {
                                                      return _buildTransaksi(
                                                          item);
                                                    } else if (item['type'] ==
                                                            'hutang_create' ||
                                                        item['type'] ==
                                                            'piutang_create') {
                                                      return _buildBuatHutangPiutang(
                                                          item);
                                                    } else {
                                                      return _buildBayarHutangPiutang(
                                                          item);
                                                    }
                                                  }).toList(),
                                                ),
                                        ),
                                        SizedBox(height: 20.h),
                                      ],
                                    );
                                  },
                                  padding: EdgeInsets.only(
                                    bottom: MediaQuery.of(context).size.height *
                                        0.14.h,
                                  ),
                                ),
                    ),
                  ],
                ),
              ])),
    );
  }

  Widget _buildBuatHutangPiutang(Map<String, dynamic> item) {
    final isDebt = item['type'] == 'hutang_create';
    final nama = item['nama'] ?? (isDebt ? 'Hutang' : 'Piutang');
    final jumlah = (item['jumlah'] is int)
        ? (item['jumlah'] as int).toDouble()
        : (item['jumlah'] as num).toDouble();
    final formattedJumlah = currencyFormatter.format(jumlah);
    final waktu = item['tanggal'].toDate();
    final timeStr = _getTransactionTimeDisplay(waktu);
    final catatan = item['catatan'] ?? '';

    final Color categoryColor = isDebt ? Colors.green : Colors.red;
    final IconData icon = isDebt ? Icons.move_to_inbox : Icons.outbox_rounded;

    final bool isTapped = _tappedItemId == item['id'];
    final Color backgroundColor = isTapped ? Colors.grey[300]! : Colors.white;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        color: backgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 2,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTapDown: (_) {
            setState(() {
              _tappedItemId = item['id'];
            });
          },
          onTapCancel: () {
            setState(() {
              _tappedItemId = null;
            });
          },
          onTap: () async {
            await Future.delayed(const Duration(milliseconds: 150));
            setState(() {
              _tappedItemId = null;
            });

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => Detailhutang(
                  jenisTransaksi: isDebt ? 'hutang' : 'piutang',
                  transactionData: item['data'],
                ),
              ),
            ).then((result) {
              if (result == true) {
                fetchAllTransactions();
              }
            });
          },
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            child: Row(
              children: [
                Container(
                  width: 40.w,
                  height: 40.h,
                  decoration: BoxDecoration(
                    color: categoryColor,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.4),
                        blurRadius: 5,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      color: Colors.white,
                      size: 15.sp,
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isDebt ? 'Buat Hutang | $nama' : 'Buat Piutang | $nama',
                        style: TextStyle(
                          fontFamily: 'OpenSans 2',
                          fontSize: 14.sp,
                        ),
                      ),
                      if (catatan.isNotEmpty) ...[
                        SizedBox(height: 2.h),
                        Text(
                          catatan,
                          style: TextStyle(
                            fontFamily: 'OpenSans 2',
                            fontSize: 13.sp,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isDebt ? '+ $formattedJumlah' : '- $formattedJumlah',
                      style: TextStyle(
                        color: isDebt ? Colors.green : Colors.red,
                        fontFamily: 'Lato',
                        fontSize: 14.sp,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[600],
                        fontFamily: 'OpenSans 2',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBayarHutangPiutang(Map<String, dynamic> item) {
    final isDebt = item['type'] == 'hutang' || item['type'] == 'hutang_create';
    final nama = item['nama'] ?? (isDebt ? 'Hutang' : 'Piutang');
    final jumlah = (item['jumlah'] is int)
        ? (item['jumlah'] as int).toDouble()
        : (item['jumlah'] as num).toDouble();
    final formattedJumlah = currencyFormatter.format(jumlah);
    final waktu = item['tanggal'].toDate();
    final timeStr = _getTransactionTimeDisplay(waktu);

    final Color categoryColor = isDebt ? Colors.green : Colors.red;
    final IconData icon = isDebt ? Icons.move_to_inbox : Icons.outbox_rounded;

    final bool isTapped = _tappedItemId == item['id'];
    final Color backgroundColor = isTapped ? Colors.grey[300]! : Colors.white;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        color: backgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 2,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTapDown: (_) {
            setState(() {
              _tappedItemId = item['id'];
            });
          },
          onTapCancel: () {
            setState(() {
              _tappedItemId = null;
            });
          },
          onTap: () async {
            await Future.delayed(const Duration(milliseconds: 150));
            setState(() {
              _tappedItemId = null;
            });

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => Detailhutang(
                  jenisTransaksi: item['type'],
                  transactionData: item['data'],
                ),
              ),
            ).then((result) {
              if (result == true) {
                fetchAllTransactions();
              }
            });
          },
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            child: Row(
              children: [
                Container(
                  width: 40.w,
                  height: 40.h,
                  decoration: BoxDecoration(
                    color: categoryColor,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.4),
                        blurRadius: 5,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      color: Colors.white,
                      size: 15.sp,
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (isDebt ? 'Bayar Hutang' : 'Terima Piutang') +
                            ' | $nama',
                        style: TextStyle(
                          fontFamily: 'OpenSans 2',
                          fontSize: 14.sp,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isDebt ? '- $formattedJumlah' : '+ $formattedJumlah',
                      style: TextStyle(
                        color: isDebt ? Colors.red : Colors.green,
                        fontFamily: 'Lato',
                        fontSize: 14.sp,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[600],
                        fontFamily: 'OpenSans 2',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaginationControls() {
    final actualTotalPages = (allCombinedTransactions.length / pageSize).ceil();

    if (actualTotalPages <= 1 && allCombinedTransactions.isEmpty) {
      return Container(height: 16.h);
    }

    final List<Widget> pageButtons = [];

    int startPage = 1;
    int endPage = actualTotalPages;

    if (actualTotalPages > 5) {
      startPage = currentPage - 2;
      endPage = currentPage + 2;

      if (startPage < 1) {
        startPage = 1;
        endPage = 5;
      } else if (endPage > actualTotalPages) {
        endPage = actualTotalPages;
        startPage = actualTotalPages - 4;
      }
    }

    for (int i = startPage; i <= endPage; i++) {
      pageButtons.add(
        Container(
          margin: const EdgeInsets.symmetric(),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  currentPage == i ? Color(0xFF03346E) : Colors.white,
              foregroundColor: currentPage == i ? Colors.white : Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              minimumSize: Size(40.sp, 40.sp),
              padding: EdgeInsets.zero,
            ),
            onPressed: () => _goToPage(i),
            child: Text('$i'),
          ),
        ),
      );
    }

    return Container(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Previous page button
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed:
                currentPage > 1 ? () => _goToPage(currentPage - 1) : null,
          ),
          ...pageButtons,
          // Next page button
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: currentPage < actualTotalPages
                ? () => _goToPage(currentPage + 1)
                : null,
          ),
        ],
      ),
    );
  }

  String TanggalPerTransaksi(String dateKey) {
    try {
      if (filterType == 'Tahunan') {
        final parsed = DateFormat('MMMM yyyy', 'id_ID').parse(dateKey);
        return DateFormat('MMMM', 'id_ID').format(parsed);
      } else if (filterType == 'Bulanan') {
        // For monthly filter, add month number
        final parsed = DateFormat('d MMMM yyyy', 'id_ID').parse(dateKey);
        return '${_getDayName(dateKey)}, ${DateFormat('d', 'id_ID').format(parsed)} ${DateFormat('MMMM', 'id_ID').format(parsed)} ${DateFormat('yyyy', 'id_ID').format(parsed)}';
      } else if (startDate != null && endDate != null || selectedDate != null) {
        // For custom date range or single date
        return '${_getDayName(dateKey)}, $dateKey';
      } else {
        // Default format
        return '${_getDayName(dateKey)}, $dateKey';
      }
    } catch (e) {
      print('Error formatting date: $e');
      return dateKey;
    }
  }

  Widget _buildDayDetailsInYearlyView(List<dynamic> transactions) {
    Map<String, List<dynamic>> dayGroups = {};

    for (var transaction in transactions) {
      DateTime waktu;

      if (transaction is Map<String, dynamic>) {
        if (transaction['type'] == 'transaction') {
          final data = transaction['data'] as Map<String, dynamic>;
          waktu = (data['waktu'] as Timestamp).toDate();
        } else if (transaction['type'] == 'hutang' ||
            transaction['type'] == 'piutang' ||
            transaction['type'] == 'hutang_create' ||
            transaction['type'] == 'piutang_create') {
          waktu = transaction['tanggal'].toDate();
        } else {
          continue;
        }
      } else if (transaction is DocumentSnapshot) {
        final data = transaction.data() as Map<String, dynamic>;
        waktu = (data['waktu'] as Timestamp).toDate();
      } else {
        continue;
      }

      final dayKey = DateFormat('d MMMM y', 'id_ID').format(waktu);

      if (!dayGroups.containsKey(dayKey)) {
        dayGroups[dayKey] = [];
      }
      dayGroups[dayKey]!.add(transaction);
    }

    List<Widget> dayWidgets = [];

    final sortedDays = dayGroups.keys.toList()
      ..sort((a, b) {
        try {
          final dateA = DateFormat('d MMMM y', 'id_ID').parse(a);
          final dateB = DateFormat('d MMMM y', 'id_ID').parse(b);
          return dateB.compareTo(dateA); // Descending order (newest first)
        } catch (e) {
          return 0;
        }
      });

    for (String day in sortedDays) {
      final docs = dayGroups[day]!;
      String dayOfWeek = '';
      try {
        final parsed = DateFormat('d MMMM y', 'id_ID').parse(day);
        dayOfWeek = DateFormat('EEEE', 'id_ID').format(parsed);
      } catch (e) {
        print('Error getting day of week: $e');
      }

      dayWidgets.add(
        Container(
          width: double.infinity,
          color: Colors.white,
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
          child: Text(
            '$dayOfWeek, $day',
            style: TextStyle(
              fontSize: 14.sp,
              fontFamily: 'OpenSans',
            ),
          ),
        ),
      );

      // Add transactions for this day
      for (var transaction in docs) {
        if (transaction is Map<String, dynamic>) {
          if (transaction['type'] == 'transaction') {
            dayWidgets.add(_buildTransaksi(transaction));
          } else if (transaction['type'] == 'hutang_create' ||
              transaction['type'] == 'piutang_create') {
            dayWidgets.add(_buildBuatHutangPiutang(transaction));
          } else if (transaction['type'] == 'hutang' ||
              transaction['type'] == 'piutang') {
            dayWidgets.add(_buildBayarHutangPiutang(transaction));
          }
        } else {
          dayWidgets.add(_buildTransaksi(transaction));
        }
      }
    }

    return Column(children: dayWidgets);
  }

  Widget _buildTransaksi(dynamic item) {
    if (item is Map<String, dynamic> &&
        (item['type'] == 'hutang' || item['type'] == 'piutang')) {
      return _buildBayarHutangPiutang(item);
    }

    // Handle regular transaction
    DocumentSnapshot doc;
    Map<String, dynamic> data;

    if (item is Map<String, dynamic> && item['type'] == 'transaction') {
      doc = item['doc'] as DocumentSnapshot;
      data = item['data'] as Map<String, dynamic>;
    } else if (item is DocumentSnapshot) {
      doc = item;
      data = doc.data() as Map<String, dynamic>;
    } else {
      return Container();
    }

    final kategori = data['kategori'] as Map<String, dynamic>;
    final iconName = kategori['icon'] ?? 'circle';

    Color categoryColor;
    try {
      final colorValue = kategori['color'];
      if (colorValue is int) {
        categoryColor = Color(colorValue);
      } else if (colorValue is String) {
        if (colorValue.startsWith('#')) {
          categoryColor = Color(int.parse(colorValue.replaceAll('#', '0xFF')));
        } else {
          categoryColor = Color(int.parse(colorValue));
        }
      } else {
        categoryColor = Colors.grey;
      }
    } catch (e) {
      print('Error parsing category color: $e');
      categoryColor = Colors.grey;
    }

    final namaKategori = kategori['nama'] ?? '';
    final jumlah = (data['jumlah'] is int)
        ? (data['jumlah'] as int).toDouble()
        : (data['jumlah'] as num).toDouble();
    final type = kategori['type'] ?? '';
    final formattedJumlah = currencyFormatter.format(jumlah);
    final waktu = (data['waktu'] as Timestamp).toDate();
    final timeStr = _getTransactionTimeDisplay(waktu);
    final catatan = data['catatan'] ?? '';

    final Color transactionColor =
        type == 'pemasukan' ? Colors.green : Colors.red;

    final bool isTapped = _tappedItemId == doc.id;
    final Color backgroundColor = isTapped ? Colors.grey[300]! : Colors.white;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        color: backgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 2,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTapDown: (_) {
            setState(() {
              _tappedItemId = doc.id;
            });
          },
          onTapCancel: () {
            setState(() {
              _tappedItemId = null;
            });
          },
          onTap: () async {
            await Future.delayed(const Duration(milliseconds: 150));

            setState(() {
              _tappedItemId = null;
            });

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => DetailTransaksi(
                  transactionId: doc.id,
                  transactionData: data,
                  kategoriList: kategoriList,
                ),
              ),
            ).then((result) {
              if (result == true) {
                fetchAllTransactions();
              }
            });
          },
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            child: Row(
              children: [
                Container(
                  width: 40.w,
                  height: 40.h,
                  decoration: BoxDecoration(
                    color: categoryColor,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.4),
                        blurRadius: 5,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(
                    child: FaIcon(
                      getIconFromName(iconName),
                      color: Colors.white,
                      size: 15.sp,
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        namaKategori,
                        style: TextStyle(
                          fontFamily: 'OpenSans 2',
                          fontSize: 14.sp,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (catatan.isNotEmpty) ...[
                        SizedBox(height: 2.h),
                        Text(
                          catatan,
                          style: TextStyle(
                            fontFamily: 'OpenSans 2',
                            fontSize: 13.sp,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      type == 'pemasukan'
                          ? '+ $formattedJumlah'
                          : '- $formattedJumlah',
                      style: TextStyle(
                        color: transactionColor,
                        fontFamily: 'Lato',
                        fontSize: 14.sp,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[600],
                        fontFamily: 'OpenSans 2',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContainerTotal(String label, double amount, Color color,
      {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 15.sp,
            fontFamily: 'OpenSans 1',
          ),
        ),
        Text(
          currencyFormatter.format(amount),
          style: TextStyle(
            fontSize: 15.sp,
            color: color,
            fontFamily: 'Lato',
          ),
        ),
      ],
    );
  }

  Widget _buildTransaksiKosong() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long, size: 50.sp, color: Colors.black45),
          SizedBox(height: 16.h),
          Text(
            'Tidak ada transaksi',
            style: TextStyle(
              fontSize: 18.sp,
              color: Colors.black45,
              fontFamily: 'OpenSans',
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }
}
