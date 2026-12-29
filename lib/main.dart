import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KangaPlusApp());
}

class KangaPlusApp extends StatefulWidget {
  const KangaPlusApp({super.key});

  @override
  State<KangaPlusApp> createState() => _KangaPlusAppState();

  static _KangaPlusAppState? of(BuildContext context) =>
      context.findAncestorStateOfType<_KangaPlusAppState>();
}

class _KangaPlusAppState extends State<KangaPlusApp> {
  ThemeMode _themeMode = ThemeMode.dark;

  void toggleTheme(bool isDark) {
    setState(() {
      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KANGA+ - Contrôle Parental & Sécurité',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF173B65),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF173B65),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0B1F38),
      ),
      themeMode: _themeMode,
      home: const SplashScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

// 1. SPLASH SCREEN ANIMÉ
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(_controller);
    _controller.forward();

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1F38),
      body: Center(
        child: FadeTransition(
          opacity: _opacityAnimation,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: const Color(0xFF173B65),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF35D6A0).withOpacity(0.3),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: const Center(
                  child: Text(
                    'K+',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'KANGA+',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Protection Numérique & Contrôle Parental',
                style: TextStyle(
                  color: Color(0xFF35D6A0),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// 2. HOME SCREEN PRINCIPAL AVEC DRAWER & TABS
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  bool _isAntiUninstallActive = false;
  String? _storedPinHash;

  // Listes de blocage
  List<String> _blockedUrls = [
    'betclic.com', 'winamax.fr', 'unibet.fr', 'pmu.fr', 'parionsport.fdj.fr',
    'zebet.fr', 'bwin.fr', 'twitter.com', 'x.com', 'facebook.com', 'instagram.com',
    'pornhub.com', 'xvideos.com', 'xnxx.com'
  ];

  List<String> _blockedApps = [
    'com.betclic.sport',
    'com.winamax.sports',
    'com.unibet.sport',
    'com.pmu.hippique.turf'
  ];

  // Contrôleurs de saisie
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _appController = TextEditingController();

  static const platform = MethodChannel('com.example.kanga_plus/control');

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();

    // Vérifier si le PIN est configuré
    String? storedPin = prefs.getString('user_pin');
    if (storedPin == null || storedPin.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showInitialPinSetupDialog();
      });
    } else {
      setState(() => _storedPinHash = storedPin);
    }

    // Charger URLs et Apps sauvegardées
    final savedUrls = prefs.getStringList('blocked_urls');
    if (savedUrls != null) setState(() => _blockedUrls = savedUrls);

    final savedApps = prefs.getStringList('blocked_apps');
    if (savedApps != null) setState(() => _blockedApps = savedApps);

    try {
      final bool isAdmin = await platform.invokeMethod('isDeviceAdminActive') ?? false;
      setState(() => _isAntiUninstallActive = isAdmin);
    } catch (_) {}
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('blocked_urls', _blockedUrls);
    await prefs.setStringList('blocked_apps', _blockedApps);
  }

  String _hashPin(String pin) {
    var bytes = utf8.encode(pin);
    var digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> _showInitialPinSetupDialog() async {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Sécurité KANGA+ : Code PIN requis'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '⚠️ TRÈS IMPORTANT :\nCe code PIN doit impérativement être créé par un parent, un tuteur ou un proche de confiance.\n\nNe le donnez jamais à l\'enfant protégé.',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: pinController,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'Créer un code PIN (4 à 6 chiffres)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: confirmController,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: 'Confirmer le code PIN',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              String pin = pinController.text.trim();
              String confirm = confirmController.text.trim();
              if (pin.length >= 4 && pin == confirm) {
                final prefs = await SharedPreferences.getInstance();
                String hashed = _hashPin(pin);
                await prefs.setString('user_pin', hashed);
                setState(() => _storedPinHash = hashed);
                if (mounted) Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Code PIN enregistré avec succès par le parent !')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Les codes PIN ne correspondent pas ou sont trop courts.')),
                );
              }
            },
            child: const Text('Enregistrer le PIN'),
          ),
        ],
      ),
    );
  }

  Future<bool?> _verifyPinWithDialog() async {
    final pinController = TextEditingController();
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Vérification du Code PIN Parent'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Cette action sensible nécessite le code PIN défini par le parent ou tuteur.'),
            const SizedBox(height: 16),
            TextField(
              controller: pinController,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Code PIN',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              String? storedHash = prefs.getString('user_pin');
              String inputHash = _hashPin(pinController.text.trim());
              if (storedHash != null && storedHash == inputHash) {
                Navigator.pop(context, true);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Code PIN incorrect')),
                );
              }
            },
            child: const Text('Valider'),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleAntiUninstall(bool value) async {
    bool? confirmed = await _verifyPinWithDialog();
    if (confirmed != true) return;

    try {
      if (value) {
        await platform.invokeMethod('requestDeviceAdmin');
        await platform.invokeMethod('setUninstallBlocked', {'block': true});
      } else {
        await platform.invokeMethod('setUninstallBlocked', {'block': false});
      }
      setState(() => _isAntiUninstallActive = value);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur administrateur: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final List<Widget> pages = [
      _buildDashboardTab(),
      _buildUrlsTab(),
      _buildAppsTab(),
      _buildSecurityTab(),
      _buildAboutTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text([
          'Tableau de bord KANGA+',
          'Blocage Sites & URLs',
          'Applications Bloquées',
          'Sécurité & Code PIN',
          'À propos & Fonctionnement'
        ][_currentIndex]),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(isDark ? Icons.wb_sunny : Icons.nightlight_round),
            tooltip: 'Changer de thème',
            onPressed: () {
              KangaPlusApp.of(context)?.toggleTheme(!isDark);
            },
          ),
        ],
      ),
      drawer: _buildDrawer(isDark),
      body: pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex > 3 ? 3 : _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF35D6A0),
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Accueil'),
          BottomNavigationBarItem(icon: Icon(Icons.web), label: 'Sites'),
          BottomNavigationBarItem(icon: Icon(Icons.apps), label: 'Apps'),
          BottomNavigationBarItem(icon: Icon(Icons.security), label: 'Sécurité'),
        ],
      ),
    );
  }

  Widget _buildDrawer(bool isDark) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              color: Color(0xFF173B65),
            ),
            accountName: const Text('KANGA+ Protection', style: TextStyle(fontWeight: FontWeight.bold)),
            accountEmail: const Text('Contrôle Parental & Adulte -18'),
            currentAccountPicture: CircleAvatar(
              backgroundColor: const Color(0xFF35D6A0),
              child: const Text('K+', style: TextStyle(color: Color(0xFF0B1F38), fontWeight: FontWeight.bold, fontSize: 22)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dashboard),
            title: const Text('Tableau de bord'),
            selected: _currentIndex == 0,
            onTap: () { setState(() => _currentIndex = 0); Navigator.pop(context); },
          ),
          ListTile(
            leading: const Icon(Icons.web),
            title: const Text('Bloquer des Sites & URLs (-18, Paris)'),
            selected: _currentIndex == 1,
            onTap: () { setState(() => _currentIndex = 1); Navigator.pop(context); },
          ),
          ListTile(
            leading: const Icon(Icons.apps),
            title: const Text('Bloquer des Applications mobiles'),
            selected: _currentIndex == 2,
            onTap: () { setState(() => _currentIndex = 2); Navigator.pop(context); },
          ),
          ListTile(
            leading: const Icon(Icons.security),
            title: const Text('Sécurité & Gestion du Code PIN'),
            selected: _currentIndex == 3,
            onTap: () { setState(() => _currentIndex = 3); Navigator.pop(context); },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info),
            title: const Text('À propos & Mode d\'emploi'),
            selected: _currentIndex == 4,
            onTap: () { setState(() => _currentIndex = 4); Navigator.pop(context); },
          ),
        ],
      ),
    );
  }

  // ONGLET 1 : TABLEAU DE BORD
  Widget _buildDashboardTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF173B65), Color(0xFF0B1F38)],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.shield, color: Color(0xFF35D6A0), size: 48),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('Protection Active', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text('Paris sportifs, sites -18 et réseaux sociaux sous surveillance.', style: TextStyle(color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text('Résumé des restrictions actives', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _buildInfoCard(Icons.web_asset, 'Sites & URLs bloqués', '${_blockedUrls.length} domaines indexés (Paris, Porno, Réseaux sociaux)'),
          _buildInfoCard(Icons.phone_android, 'Applications bloquées', '${_blockedApps.length} applications sur le téléphone'),
          _buildInfoCard(Icons.lock, 'Code PIN Parent', _storedPinHash != null ? 'Configuré et sécurisé (SHA-256)' : 'Non configuré'),
          _buildInfoCard(Icons.admin_panel_settings, 'Anti-désinstallation', _isAntiUninstallActive ? 'Actif (Admin Device)' : 'Inactif'),
        ],
      ),
    );
  }

  Widget _buildInfoCard(IconData icon, String title, String subtitle) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF173B65)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
      ),
    );
  }

  // ONGLET 2 : SITES & URLS (-18, PARIS)
  Widget _buildUrlsTab() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Ajouter un site ou URL complet à bloquer :', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _urlController,
                  decoration: const InputDecoration(
                    hintText: 'ex: sitederencontre.com ou xvideos.com',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  String url = _urlController.text.trim().toLowerCase();
                  if (url.isNotEmpty && !_blockedUrls.contains(url)) {
                    setState(() => _blockedUrls.add(url));
                    _urlController.clear();
                    _saveData();
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Site ajouté à la liste noire')));
                  }
                },
                child: const Text('Bloquer'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Domaines & URLs bloqués (-18, Paris, Réseaux sociaux) :', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: _blockedUrls.length,
              itemBuilder: (context, index) {
                final item = _blockedUrls[index];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.block, color: Colors.red),
                    title: Text(item),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.grey),
                      onPressed: () async {
                        bool? ok = await _verifyPinWithDialog();
                        if (ok == true) {
                          setState(() => _blockedUrls.remove(item));
                          _saveData();
                        }
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ONGLET 3 : APPLICATIONS MOBILES
  Widget _buildAppsTab() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Bloquer une application installée (Nom de package) :', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _appController,
                  decoration: const InputDecoration(
                    hintText: 'ex: com.betclic.sport',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  String app = _appController.text.trim();
                  if (app.isNotEmpty && !_blockedApps.contains(app)) {
                    setState(() => _blockedApps.add(app));
                    _appController.clear();
                    _saveData();
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Application bloquée avec succès')));
                  }
                },
                child: const Text('Bloquer'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Applications sous surveillance :', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: _blockedApps.length,
              itemBuilder: (context, index) {
                final appPkg = _blockedApps[index];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.phone_android, color: Color(0xFF173B65)),
                    title: Text(appPkg),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.grey),
                      onPressed: () async {
                        bool? ok = await _verifyPinWithDialog();
                        if (ok == true) {
                          setState(() => _blockedApps.remove(appPkg));
                          _saveData();
                        }
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ONGLET 4 : SÉCURITÉ & PIN
  Widget _buildSecurityTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            color: const Color(0xFF173B65).withOpacity(0.1),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: SwitchListTile(
                title: const Text('Verrou Anti-Désinstallation', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Empêche la suppression de l\'application sans le code PIN parent.'),
                value: _isAntiUninstallActive,
                onChanged: _toggleAntiUninstall,
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Gestion du Code PIN Parent', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
            'Rappel de sécurité :\nLe code PIN doit impérativement être configuré par un parent, tuteur ou proche de confiance. L\'enfant ne doit jamais le connaître.',
            style: TextStyle(color: Colors.grey, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            icon: const Icon(Icons.lock_reset),
            label: const Text('Modifier le Code PIN Parent'),
            onPressed: () async {
              bool? ok = await _verifyPinWithDialog();
              if (ok == true) {
                _showInitialPinSetupDialog();
              }
            },
          ),
        ],
      ),
    );
  }

  // ONGLET 5 : À PROPOS & MODE D'EMPLOI
  Widget _buildAboutTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text('À propos de KANGA+', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF173B65))),
          SizedBox(height: 12),
          Text(
            'KANGA+ est une application professionnelle de contrôle parental et de protection numérique conçue pour bloquer l\'accès aux sites de paris sportifs, aux contenus adultes (-18 ans), aux réseaux sociaux et aux applications indésirables.',
            style: TextStyle(fontSize: 14, height: 1.5),
          ),
          SizedBox(height: 20),
          Text('Mode d\'emploi & Recommandations :', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text(
            '1. Configuration par un tiers : Le code PIN doit être défini par un parent ou un proche.\n'
            '2. Mode Fort : Activez l\'anti-désinstallation pour empêcher toute suppression non autorisée.\n'
            '3. Indexation complète : Ajoutez n\'importe quel site par son URL complète (ex: xvideos.com, betclic.com) pour un blocage instantané.\n'
            '4. Surveillance mobile : Saisissez les packages des applications Android à bloquer.',
            style: TextStyle(fontSize: 13, height: 1.6),
          ),
        ],
      ),
    );
  }
}
