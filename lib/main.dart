import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BetBlockerApp());
}

class BetBlockerApp extends StatelessWidget {
  const BetBlockerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KANGA+ - Mode Fort',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Color(0xFF173B65), // Bleu marine KANGA+
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        indicatorColor: Color(0xFF35D6A0), // Vert KANGA+ accent
        scaffoldBackgroundColor: const Color(0xFF0B1F38), // Bleu nuit foncé
      ),
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isAntiUninstallActive = false;
  List<String> _customBlockedKeywords = [
    'betclic', 'winamax', 'unibet', 'pmu', 'parionsport', 'zebet', 'bwin',
    'twitter.com', 'x.com', 'facebook.com', 'instagram.com'
  ];
  final TextEditingController _keywordController = TextEditingController();
  static const platform = MethodChannel('com.example.kanga_plus/control');

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Vérifier si un PIN existe, sinon forcer sa création
    String? storedPin = prefs.getString('user_pin');
    if (storedPin == null || storedPin.isEmpty) {
      // Attendre que le widget soit monté pour afficher le dialogue de création de PIN
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showCreatePinDialog();
      });
    }

    final savedKeywords = prefs.getStringList('custom_keywords');
    if (savedKeywords != null) {
      setState(() {
        _customBlockedKeywords = savedKeywords;
      });
    }

    try {
      final bool isAdmin = await platform.invokeMethod('isDeviceAdminActive') ?? false;
      setState(() {
        _isAntiUninstallActive = isAdmin;
      });
    } catch (_) {}
  }

  String _hashPin(String pin) {
    var bytes = utf8.encode(pin);
    var digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> _showCreatePinDialog() async {
    TextEditingController pinController = TextEditingController();
    TextEditingController confirmController = TextEditingController();

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Sécurité - Création du Code PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Définissez un code PIN secret. Il sera indispensable pour désactiver le mode anti-désinstallation ou modifier les règles.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Code PIN (4 à 6 chiffres)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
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
                  await prefs.setString('user_pin', _hashPin(pin));
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Code PIN enregistré avec succès !')),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Les codes PIN ne correspondent pas ou sont trop courts (min 4 chiffres).')),
                  );
                }
              },
              child: const Text('Enregistrer'),
            ),
          ],
        );
      },
    );
  }

  Future<bool?> _showPinDialog() async {
    TextEditingController pinController = TextEditingController();
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Mode Fort - Vérification PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Entrez votre code PIN secret pour continuer.',
              ),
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
              child: const Text('Confirmer'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _toggleAntiUninstall(bool value) async {
    bool? confirmed = await _showPinDialog();
    if (confirmed != true) return;

    if (value) {
      try {
        await platform.invokeMethod('requestDeviceAdmin');
        await platform.invokeMethod('setUninstallBlocked', {'block': true});
        setState(() {
          _isAntiUninstallActive = true;
        });
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur activation Admin: $e')),
        );
      }
    } else {
      try {
        await platform.invokeMethod('setUninstallBlocked', {'block': false});
        setState(() {
          _isAntiUninstallActive = false;
        });
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur désactivation Admin: $e')),
        );
      }
    }
  }

  void _addKeyword() {
    String keyword = _keywordController.text.trim().toLowerCase();
    if (keyword.isNotEmpty && !_customBlockedKeywords.contains(keyword)) {
      setState(() {
        _customBlockedKeywords.add(keyword);
        _keywordController.clear();
      });
      _saveBlockedKeywords();
    }
  }

  void _removeKeyword(String keyword) async {
    bool? confirmed = await _showPinDialog();
    if (confirmed != true) return;

    setState(() {
      _customBlockedKeywords.remove(keyword);
    });
    _saveBlockedKeywords();
  }

  Future<void> _saveBlockedKeywords() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('custom_keywords', _customBlockedKeywords);
    try {
      await platform.invokeMethod('updateBlockedKeywords', {'keywords': _customBlockedKeywords});
    } on PlatformException catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('KANGA+ - Mode Fort & Anti-Désinstallation'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: Colors.white.withOpacity(0.05),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: SwitchListTile(
                  title: const Text(
                    'Verrou Anti-Désinstallation',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text(
                    'Empêche la suppression de l\'application sans code PIN.',
                  ),
                  value: _isAntiUninstallActive,
                  onChanged: _toggleAntiUninstall,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Ajouter un site ou un mot-clé personnalisé à bloquer :',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _keywordController,
                    decoration: const InputDecoration(
                      hintText: 'ex: 1xbet, casino, etc.',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _addKeyword,
                  child: const Text('Ajouter'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Mots-clés et URL bloqués :',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: _customBlockedKeywords.length,
                itemBuilder: (context, index) {
                  final keyword = _customBlockedKeywords[index];
                  return Card(
                    child: ListTile(
                      title: Text(keyword),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.redAccent),
                        onPressed: () => _removeKeyword(keyword),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              '🔒 Mode Fort Ultra : Code PIN chiffré (SHA-256) défini par l\'utilisateur.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFF64768A)), // Gris clair KANGA+
            ),
          ],
        ),
      ),
    );
  }
}
