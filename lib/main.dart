import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://fwczwapxzxcylpmqjjvh.supabase.co';
const supabaseAnonKey = 'sb_publishable_zgcVJA37fgC3HqRCh0Q3CQ_hFuQDXfY';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  runApp(const DoctorApp());
}

SupabaseClient get db => Supabase.instance.client;

class DoctorApp extends StatelessWidget {
  const DoctorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Doctor Appointment',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
      ),
      home: const HomeScreen(),
    );
  }
}

// ---------------------------------------------------------------- Home

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [const DoctorListScreen(), const MyAppointmentsScreen()];
    return Scaffold(
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.medical_services_outlined),
              selectedIcon: Icon(Icons.medical_services),
              label: 'Doctors'),
          NavigationDestination(
              icon: Icon(Icons.event_note_outlined),
              selectedIcon: Icon(Icons.event_note),
              label: 'My Appointments'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Doctors

class DoctorListScreen extends StatefulWidget {
  const DoctorListScreen({super.key});

  @override
  State<DoctorListScreen> createState() => _DoctorListScreenState();
}

class _DoctorListScreenState extends State<DoctorListScreen> {
  late Future<List<Map<String, dynamic>>> _future;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final data = await db.from('doctors').select().order('name');
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search doctor or specialization',
                prefixIcon: const Icon(Icons.search),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (v) => setState(() => _query = v.toLowerCase()),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Could not load doctors.\n${snap.error}',
                          textAlign: TextAlign.center),
                    ),
                  );
                }
                final list = snap.data!.where((d) {
                  final text =
                      '${d['name']} ${d['specialization']}'.toLowerCase();
                  return text.contains(_query);
                }).toList();
                if (list.isEmpty) {
                  return const Center(child: Text('No doctors found'));
                }
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    itemBuilder: (_, i) => DoctorCard(doctor: list[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class DoctorCard extends StatelessWidget {
  final Map<String, dynamic> doctor;
  const DoctorCard({super.key, required this.doctor});

  @override
  Widget build(BuildContext context) {
    final name = (doctor['name'] ?? '').toString();
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          radius: 28,
          child: Text(name.isNotEmpty ? name[0] : '?',
              style: const TextStyle(fontSize: 22)),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
            '${doctor['specialization'] ?? ''}\n'
            '${doctor['experience'] ?? 0} yrs experience  •  Fee ₹${doctor['fee'] ?? 0}',
            style: const TextStyle(height: 1.4)),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => BookingScreen(doctor: doctor)),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Booking

class BookingScreen extends StatefulWidget {
  final Map<String, dynamic> doctor;
  const BookingScreen({super.key, required this.doctor});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  static const slots = [
    '09:00 AM', '09:30 AM', '10:00 AM', '10:30 AM', '11:00 AM', '11:30 AM',
    '02:00 PM', '02:30 PM', '03:00 PM', '03:30 PM', '04:00 PM', '04:30 PM',
  ];

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  String? _slot;
  Set<String> _booked = {};
  bool _loadingSlots = false;
  bool _saving = false;

  String get _dateStr => DateFormat('yyyy-MM-dd').format(_date);

  @override
  void initState() {
    super.initState();
    _loadBooked();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _loadBooked() async {
    setState(() {
      _loadingSlots = true;
      _slot = null;
    });
    try {
      final data = await db
          .from('appointments')
          .select('time_slot')
          .eq('doctor_id', widget.doctor['id'])
          .eq('appointment_date', _dateStr);
      _booked = {for (final r in data) r['time_slot'].toString()};
    } catch (_) {
      _booked = {};
    }
    if (mounted) setState(() => _loadingSlots = false);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (d != null) {
      setState(() => _date = d);
      _loadBooked();
    }
  }

  Future<void> _book() async {
    if (!_formKey.currentState!.validate()) return;
    if (_slot == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Please select a time slot')));
      return;
    }
    setState(() => _saving = true);
    try {
      await db.from('appointments').insert({
        'doctor_id': widget.doctor['id'],
        'patient_name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'appointment_date': _dateStr,
        'time_slot': _slot,
      });
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 48),
          title: const Text('Appointment Booked'),
          content: Text(
              '${widget.doctor['name']}\n'
              '${DateFormat('dd MMM yyyy').format(_date)} at $_slot'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'))
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } on PostgrestException catch (e) {
      if (!mounted) return;
      final msg = e.code == '23505'
          ? 'That slot was just taken. Please pick another.'
          : 'Booking failed: ${e.message}';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      _loadBooked();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Booking failed: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.doctor;
    return Scaffold(
      appBar: AppBar(title: Text('Book: ${d['name']}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.local_hospital),
              title: Text('${d['specialization']}'),
              subtitle: Text(
                  '${d['experience']} yrs experience  •  Fee ₹${d['fee']}'),
            ),
          ),
          const SizedBox(height: 12),
          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(
                      labelText: 'Patient name',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'Enter patient name'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'Phone number',
                      prefixIcon: Icon(Icons.phone),
                      border: OutlineInputBorder()),
                  validator: (v) => (v == null ||
                          !RegExp(r'^\d{10}$').hasMatch(v.trim()))
                      ? 'Enter a 10-digit phone number'
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month),
            label: Text(DateFormat('EEE, dd MMM yyyy').format(_date)),
          ),
          const SizedBox(height: 16),
          const Text('Select time slot',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          if (_loadingSlots)
            const Center(child: CircularProgressIndicator())
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: slots.map((s) {
                final taken = _booked.contains(s);
                return ChoiceChip(
                  label: Text(s),
                  selected: _slot == s,
                  onSelected: taken ? null : (_) => setState(() => _slot = s),
                );
              }).toList(),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _book,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            child: _saving
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Confirm Appointment'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- My appointments

class MyAppointmentsScreen extends StatefulWidget {
  const MyAppointmentsScreen({super.key});

  @override
  State<MyAppointmentsScreen> createState() => _MyAppointmentsScreenState();
}

class _MyAppointmentsScreenState extends State<MyAppointmentsScreen> {
  final _phone = TextEditingController();
  List<Map<String, dynamic>>? _items;
  bool _loading = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final p = _phone.text.trim();
    if (!RegExp(r'^\d{10}$').hasMatch(p)) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a 10-digit phone number')));
      return;
    }
    setState(() => _loading = true);
    try {
      final data = await db
          .from('appointments')
          .select('*, doctors(name, specialization)')
          .eq('phone', p)
          .order('appointment_date');
      _items = List<Map<String, dynamic>>.from(data);
    } catch (e) {
      _items = [];
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _cancel(Map<String, dynamic> a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel appointment?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes, cancel')),
        ],
      ),
    );
    if (ok == true) {
      await db.from('appointments').delete().eq('id', a['id']);
      _search();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                        labelText: 'Your phone number',
                        prefixIcon: Icon(Icons.phone),
                        border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _search, child: const Text('Find')),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _items == null
                      ? const Center(
                          child: Text(
                              'Enter your phone number to see appointments'))
                      : _items!.isEmpty
                          ? const Center(child: Text('No appointments found'))
                          : ListView.builder(
                              itemCount: _items!.length,
                              itemBuilder: (_, i) {
                                final a = _items![i];
                                final doc = a['doctors'] ?? {};
                                final date = DateFormat('dd MMM yyyy').format(
                                    DateTime.parse(
                                        a['appointment_date'].toString()));
                                return Card(
                                  child: ListTile(
                                    leading: const Icon(Icons.event_available),
                                    title: Text('${doc['name'] ?? 'Doctor'}'),
                                    subtitle: Text(
                                        '${doc['specialization'] ?? ''}\n$date at ${a['time_slot']}'),
                                    isThreeLine: true,
                                    trailing: IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          color: Colors.red),
                                      onPressed: () => _cancel(a),
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
