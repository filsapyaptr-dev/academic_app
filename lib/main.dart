import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';

void main() {
  runApp(const AcademicApp());
}

class AcademicApp extends StatelessWidget {
  const AcademicApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Academic Planner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        // Menggunakan skema warna Slate Dark Blue dan Teal yang sangat modern
        primaryColor: const Color(0xFF0F172A),
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
        cardTheme: const CardThemeData(
          surfaceTintColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: const AuthAndMainPage(),
    );
  }
}

class AuthAndMainPage extends StatefulWidget {
  const AuthAndMainPage({Key? key}) : super(key: key);

  @override
  State<AuthAndMainPage> createState() => _AuthAndMainPageState();
}

class _AuthAndMainPageState extends State<AuthAndMainPage> {
  // Base URL mengarah ke folder API akademik baru kita
  final String baseUrl = "http://10.234.177.57/academic_api";

  // State Auth
  bool _isLoggedIn = false;
  bool _isLoginView = true;
  Map? _currentUser;

  // Controller Auth
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // State Jadwal & Dashboard
  List _schedules = [];
  int _totalSks = 0;
  int _totalMataKuliah = 0;
  bool _isLoading = false;

  int _activeTab = 0; // 0 = Dashboard & Output List, 1 = Form Input Jadwal

  // Controller Form Input Jadwal Kuliah
  final TextEditingController _courseController = TextEditingController();
  final TextEditingController _lecturerController = TextEditingController();
  final TextEditingController _roomController = TextEditingController();
  final TextEditingController _sksController = TextEditingController(text: '3');
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _timeController = TextEditingController(
    text: '08:00',
  );
  String _selectedDay = 'Senin';

  // List Hari untuk Dropdown Form
  final List<String> _days = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  @override
  void initState() {
    super.initState();
  }

  // ==================== FUNGSI AKSI BACKEND API ====================

  Future<void> _handleAuth() async {
    setState(() => _isLoading = true);
    String endpoint = _isLoginView
        ? "$baseUrl/auth.php?action=login"
        : "$baseUrl/auth.php?action=register";

    Map<String, String> bodyData = _isLoginView
        ? {"email": _emailController.text, "password": _passwordController.text}
        : {
            "name": _nameController.text,
            "email": _emailController.text,
            "password": _passwordController.text,
          };

    try {
      final response = await http.post(
        Uri.parse(endpoint),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(bodyData),
      );

      final resData = jsonDecode(response.body);
      setState(() => _isLoading = false);

      if (resData['status'] == 'success') {
        _showSnackBar(resData['message'], Colors.green);
        if (_isLoginView) {
          setState(() {
            _isLoggedIn = true;
            _currentUser = resData['user'];
          });
          _fetchScheduleData();
        } else {
          setState(() => _isLoginView = true);
        }
      } else {
        _showSnackBar(resData['message'], Colors.redAccent);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showSnackBar("Gagal terhubung ke server backend: $e", Colors.redAccent);
    }
  }

  // Ambil Data Dashboard & List Jadwal (READ)
  Future<void> _fetchScheduleData() async {
    if (_currentUser == null) return;
    setState(() => _isLoading = true);

    try {
      final response = await http.get(
        Uri.parse("$baseUrl/schedules.php?user_id=${_currentUser!['id']}"),
      );
      final resData = jsonDecode(response.body);

      if (resData['status'] == 'success') {
        setState(() {
          _totalSks = int.parse(resData['dashboard']['total_sks'].toString());
          _totalMataKuliah = int.parse(
            resData['dashboard']['total_matakuliah'].toString(),
          );
          _schedules = resData['data'];
        });
      }
    } catch (e) {
      _showSnackBar("Gagal memuat jadwal: $e", Colors.redAccent);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Tambah Jadwal Kuliah Baru (CREATE)
  Future<void> _addSchedule() async {
    if (_courseController.text.isEmpty ||
        _lecturerController.text.isEmpty ||
        _roomController.text.isEmpty) {
      _showSnackBar(
        "Kolom Nama MK, Dosen, dan Ruangan wajib diisi!",
        Colors.orange,
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/schedules.php?user_id=${_currentUser!['id']}"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "course_name": _courseController.text,
          "day": _selectedDay,
          "class_time":
              "${_timeController.text}:00", // Format ke TIME MySQL hh:mm:ss
          "room": _roomController.text,
          "lecturer": _lecturerController.text,
          "sks": int.parse(_sksController.text),
          "notes": _notesController.text,
        }),
      );

      final resData = jsonDecode(response.body);
      if (resData['status'] == 'success') {
        _showSnackBar("Jadwal Kuliah Berhasil Disimpan!", Colors.green);
        _courseController.clear();
        _lecturerController.clear();
        _roomController.clear();
        _notesController.clear();
        setState(() => _activeTab = 0);
        _fetchScheduleData();
      } else {
        _showSnackBar(resData['message'], Colors.redAccent);
      }
    } catch (e) {
      _showSnackBar("Gagal menyimpan data: $e", Colors.redAccent);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Edit Jadwal Kuliah (UPDATE)
  Future<void> _updateSchedule(
    int id,
    String name,
    String day,
    String time,
    String room,
    String lec,
    int sks,
    String notes,
  ) async {
    setState(() => _isLoading = true);
    try {
      final response = await http.put(
        Uri.parse("$baseUrl/schedules.php?user_id=${_currentUser!['id']}"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "id": id,
          "course_name": name,
          "day": day,
          "class_time": time.length == 5 ? "$time:00" : time,
          "room": room,
          "lecturer": lec,
          "sks": sks,
          "notes": notes,
        }),
      );

      final resData = jsonDecode(response.body);
      if (resData['status'] == 'success') {
        _showSnackBar("Berhasil memperbarui jadwal kuliah!", Colors.green);
        _fetchScheduleData();
      } else {
        _showSnackBar(resData['message'], Colors.redAccent);
      }
    } catch (e) {
      _showSnackBar("Gagal memperbarui data: $e", Colors.redAccent);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Hapus Jadwal Kuliah (DELETE)
  Future<void> _deleteSchedule(int id) async {
    setState(() => _isLoading = true);
    try {
      final response = await http.delete(
        Uri.parse(
          "$baseUrl/schedules.php?user_id=${_currentUser!['id']}&id=$id",
        ),
      );

      final resData = jsonDecode(response.body);
      if (resData['status'] == 'success') {
        _showSnackBar("Jadwal kuliah berhasil dihapus!", Colors.teal);
        _fetchScheduleData();
      } else {
        _showSnackBar(resData['message'], Colors.redAccent);
      }
    } catch (e) {
      _showSnackBar("Gagal menghapus jadwal: $e", Colors.redAccent);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ==================== ANTARMUKA TAMPILAN (UI) ====================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.indigo))
          : _isLoggedIn
          ? _buildMainPage()
          : _buildAuthPage(),
    );
  }

  // 1. UI HALAMAN LOGIN DAN REGISTRASI JADWAL KULIAH (SATU HALAMAN + BANNER KAMUS)
  Widget _buildAuthPage() {
    return Container(
      // Background full gradasi elegan tanpa banner gambar toko kue lagi
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF334155)],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo Minimalis Modern
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                ),
                child: const Icon(
                  Icons.insights,
                  color: Color(0xFF0EA5E9),
                  size: 42,
                ),
              ),
              const SizedBox(height: 15),
              const Text(
                "WORKSPACE ACADEMIC",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
              Text(
                _isLoginView
                    ? "Sign in to manage your daily schedules"
                    : "Create your student account matrix",
                style: TextStyle(
                  color: Colors.white.withOpacity(0.6),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 35),

              // Form Card bergaya semi-transparan (Sleek Tech)
              Card(
                color: Colors.white.withOpacity(0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.white.withOpacity(0.12)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      if (!_isLoginView) ...[
                        TextField(
                          controller: _nameController,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.black.withOpacity(0.2),
                            hintText: 'Nama Lengkap',
                            hintStyle: const TextStyle(color: Colors.white38),
                            prefixIcon: const Icon(
                              Icons.person_outline,
                              color: Color(0xFF0EA5E9),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextField(
                        controller: _emailController,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.black.withOpacity(0.2),
                          hintText: 'Email Student',
                          hintStyle: const TextStyle(color: Colors.white38),
                          prefixIcon: const Icon(
                            Icons.alternate_email,
                            color: Color(0xFF0EA5E9),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _passwordController,
                        obscureText: true,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.black.withOpacity(0.2),
                          hintText: 'Access Key (Password)',
                          hintStyle: const TextStyle(color: Colors.white38),
                          prefixIcon: const Icon(
                            Icons.lock_open_outlined,
                            color: Color(0xFF0EA5E9),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),

                      // Button Gradasi Berbentuk Kapsul Tegas
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF0EA5E9), Color(0xFF2563EB)],
                          ),
                        ),
                        child: ElevatedButton(
                          onPressed: _handleAuth,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            minimumSize: const Size(double.infinity, 52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            _isLoginView
                                ? 'INITIALIZE SESSION'
                                : 'BUILD ACCOUNT',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextButton(
                        onPressed: () =>
                            setState(() => _isLoginView = !_isLoginView),
                        child: Text(
                          _isLoginView
                              ? "Request access token? Register matrix"
                              : "Existing terminal? Access system",
                          style: const TextStyle(
                            color: Color(0xFF0EA5E9),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 2. UI HALAMAN UTAMA (SINGLE PAGE)
  Widget _buildMainPage() {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        title: Text("Portal: ${_currentUser?['name']}"),
        actions: [
          IconButton(
            icon: const Icon(Icons.power_settings_new),
            onPressed: () {
              setState(() {
                _isLoggedIn = false;
                _currentUser = null;
                _emailController.clear();
                _passwordController.clear();
              });
            },
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _activeTab,
        selectedItemColor: Colors.indigo,
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          setState(() {
            _activeTab = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: 'Jadwal Kuliah',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.edit_calendar),
            label: 'Tambah Jadwal',
          ),
        ],
      ),
      body: _activeTab == 0
          ? _buildDashboardSection()
          : _buildInputFormSection(),
    );
  }

  // SUB-UI: PANEL REKAPITULASI AKADEMIK & OUTPUT LIST JADWAL
  Widget _buildDashboardSection() {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Welcome Header Dinamis & Modern
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "STUDENT WORKSPACE",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0EA5E9),
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Halo, ${_currentUser?['name'] ?? 'Mahasiswa'}!",
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0EA5E9).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.bolt, color: Color(0xFF0EA5E9), size: 16),
                    SizedBox(width: 4),
                    Text(
                      "Aktif",
                      style: TextStyle(
                        color: Color(0xFF0EA5E9),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 25),

          // Grid Rekapitulasi SKS & MK Baru (Gaya Minimalis Bergaris)
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.withOpacity(0.15)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "BEBAN KULIAH",
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "$_totalSks SKS",
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.withOpacity(0.15)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "TOTAL MATKUL",
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "$_totalMataKuliah Kelas",
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 30),
          const Text(
            "TIMELINE AGENDA KULIAH",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Color(0xFF334155),
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 10),

          // Output List Berdesain Timeline Agenda Kerja
          Expanded(
            child: _schedules.isEmpty
                ? const Center(
                    child: Text(
                      "Belum ada agenda kuliah yang tercatat.",
                      style: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: Colors.grey,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: _schedules.length,
                    itemBuilder: (context, index) {
                      final item = _schedules[index];
                      bool isHeavySks = int.parse(item['sks'].toString()) >= 3;

                      return IntrinsicHeight(
                        child: Row(
                          children: [
                            // Batang Vertikal Timeline & Titik Indikator Urgensi
                            Column(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: isHeavySks
                                        ? const Color(0xFFEF4444)
                                        : const Color(0xFF0EA5E9),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            (isHeavySks
                                                    ? const Color(0xFFEF4444)
                                                    : const Color(0xFF0EA5E9))
                                                .withOpacity(0.4),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    width: 2,
                                    color: Colors.grey.withOpacity(0.2),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 20),

                            // Kotak Konten Jadwal Kuliah (Clean Content Card)
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 16),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.grey.withOpacity(0.12),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            "${item['day']} — Pukul ${item['class_time']}",
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: isHeavySks
                                                  ? const Color(0xFFEF4444)
                                                  : const Color(0xFF2563EB),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            item['course_name'],
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                              color: Color(0xFF1E293B),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            "Dosen: ${item['lecturer']} • Ruang: ${item['room']}",
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                          if (item['notes'] != null &&
                                              item['notes']
                                                  .toString()
                                                  .isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              "Note: ${item['notes']}",
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontStyle: FontStyle.italic,
                                                color: Colors.blueGrey,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),

                                    // Tombol Aksi CRUD Minimalis (Bukan di dalam ListTile lagi)
                                    Row(
                                      children: [
                                        IconButton(
                                          icon: const Icon(
                                            Icons.edit_note,
                                            color: Colors.amber,
                                            size: 24,
                                          ),
                                          onPressed: () =>
                                              _showEditDialog(item),
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.redAccent,
                                            size: 20,
                                          ),
                                          onPressed: () => _deleteSchedule(
                                            int.parse(item['id'].toString()),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // SUB-UI: FORM ENTRI JADWAL KULIAH BARU (CREATE)
  Widget _buildInputFormSection() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Input Jadwal Kuliah Baru",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.indigo,
            ),
          ),
          const SizedBox(height: 15),
          Card(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _selectedDay,
                          decoration: const InputDecoration(
                            labelText: "Hari Kuliah",
                          ),
                          items: _days
                              .map(
                                (d) =>
                                    DropdownMenuItem(value: d, child: Text(d)),
                              )
                              .toList(),
                          onChanged: (val) =>
                              setState(() => _selectedDay = val!),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: TextField(
                          controller: _timeController,
                          decoration: const InputDecoration(
                            labelText: "Jam Mulai (HH:MM)",
                            hintText: "Contoh: 08:00",
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: _courseController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Mata Kuliah',
                      hintText: 'Misal: Mobile Programming',
                    ),
                  ),
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _roomController,
                          decoration: const InputDecoration(
                            labelText: 'Ruangan / Tautan Kelas',
                            hintText: 'Misal: Lab 3 / Zoom',
                          ),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        flex: 1,
                        child: TextField(
                          controller: _sksController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Beban SKS',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: _lecturerController,
                    decoration: const InputDecoration(
                      labelText: 'Dosen Pengampu',
                    ),
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: _notesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Catatan Kuliah / Tugas (Opsional)',
                    ),
                  ),
                  const SizedBox(height: 25),
                  ElevatedButton.icon(
                    onPressed: _addSchedule,
                    icon: const Icon(Icons.bookmark_add),
                    label: const Text(
                      "SIMPAN JADWAL KE DATABASE",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String val,
    Color textCol,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.indigo.shade50, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: textCol, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  val,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textCol,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Popup Dialog Modifikasi Data (UPDATE)
  void _showEditDialog(Map item) {
    final TextEditingController editCourse = TextEditingController(
      text: item['course_name'],
    );
    final TextEditingController editLec = TextEditingController(
      text: item['lecturer'],
    );
    final TextEditingController editRoom = TextEditingController(
      text: item['room'],
    );
    final TextEditingController editSks = TextEditingController(
      text: item['sks'].toString(),
    );
    final TextEditingController editTime = TextEditingController(
      text: item['class_time'],
    );
    final TextEditingController editNotes = TextEditingController(
      text: item['notes'] ?? '',
    );
    String editDay = item['day'];

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text("Ubah Detail Jadwal Kuliah"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: editDay,
                  items: _days
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (val) => editDay = val!,
                  decoration: const InputDecoration(labelText: "Hari"),
                ),
                TextField(
                  controller: editTime,
                  decoration: const InputDecoration(
                    labelText: "Jam Mulai (HH:MM)",
                  ),
                ),
                TextField(
                  controller: editCourse,
                  decoration: const InputDecoration(labelText: "Mata Kuliah"),
                ),
                TextField(
                  controller: editRoom,
                  decoration: const InputDecoration(
                    labelText: "Ruangan / Link",
                  ),
                ),
                TextField(
                  controller: editSks,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: "SKS"),
                ),
                TextField(
                  controller: editLec,
                  decoration: const InputDecoration(
                    labelText: "Dosen Pengampu",
                  ),
                ),
                TextField(
                  controller: editNotes,
                  decoration: const InputDecoration(labelText: "Catatan"),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Batal"),
            ),
            ElevatedButton(
              onPressed: () {
                _updateTransaction(
                  int.parse(item['id'].toString()),
                  editCourse.text,
                  editDay,
                  editTime.text,
                  editRoom.text,
                  editLec.text,
                  int.parse(editSks.text),
                  editNotes.text,
                );
                Navigator.pop(ctx);
              },
              child: const Text("Simpan"),
            ),
          ],
        );
      },
    );
  }

  // Fungsi jembatan untuk memanggil metode _updateSchedule dari dialog
  void _updateTransaction(
    int id,
    String name,
    String day,
    String time,
    String room,
    String lec,
    int sks,
    String notes,
  ) {
    _updateSchedule(id, name, day, time, room, lec, sks, notes);
  }
}
