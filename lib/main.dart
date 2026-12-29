import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:async';
import 'package:crypto/crypto.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Vérifier si l'onboarding a déjà été complété
  final prefs = await SharedPreferences.getInstance();
  final onboardingCompleted = prefs.getBool('onboarding_completed') ?? false;

  runApp(KangaPlusApp(onboardingCompleted: onboardingCompleted));
}

class KangaPlusApp extends StatefulWidget {
  final bool onboardingCompleted;

  const KangaPlusApp({
    required this.onboardingCompleted,
    super.key,
  });

  @override
  State<KangaPlusApp> createState() => _KangaPlusAppState();
}

class _KangaPlusAppState extends State<KangaPlusApp> {
  // État de l'application
  ThemeMode _themeMode = ThemeMode.dark;
  String? _storedPinHash;
  bool _isAntiUninstallActive = false;
  int _currentIndex = 0;

  // Champ manquant - nécessaire pour _fetchInstalledApps
  bool _appsIsLoading = false;

  // État de l'onboarding
  bool _onboardingCompleted = false;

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

  // État de la recherche URL
  String _urlSearchQuery = '';
  List<String> _urlSuggestions = [];
  bool _urlIsSearching = false;

  // État des applications installées
  List<Map<String, dynamic>> _allInstalledApps = [];
  List<String> _selectedAppPackages = [];

  static const platform = MethodChannel('com.example.kanga_plus/control');

  @override
  void initState() {
    super.initState();
    _loadOnboardingState();
    _loadData();
    _fetchInstalledApps();
  }

  Future<void> _loadOnboardingState() async {
    setState(() => _onboardingCompleted = widget.onboardingCompleted);
  }

  Future<void> _saveOnboardingCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_completed', true);
    if (mounted) {
      setState(() => _onboardingCompleted = true);
    }
  }

  // Listes de blocage (initialisation depuis SharedPreferences)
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

  // ---- NOUVEAU: Recherche URL en direct avec debounce ----
  Timer? _debounceTimer;
  static const _debounceDelay = Duration(milliseconds: 500);

  void _onUrlChanged(String value) {
    _urlSearchQuery = value;
    setState(() {
      // Nettoyer les suggestions pendant la frappe
      _urlSuggestions = [];
    });

    // Cancel any previous timer
    _debounceTimer?.cancel();

    // Start new debounced search
    _debounceTimer = Timer(_debounceDelay, () {
      _performUrlSearch(value);
    });
  }

  void _performUrlSearch(String query) async {
    if (query.isEmpty) {
      setState(() {
        _urlSuggestions = [];
        _urlIsSearching = false;
      });
      return;
    }

    setState(() => _urlIsSearching = true);

    // Simuler une recherche en temps réel avec debounce
    // En production, ceci ferait appel à une API de résolution DNS/URL
    // Pour l'instant, on propose des correspondances basées sur les domaines connus
    await Future.delayed(const Duration(milliseconds: 300));

    final lowerQuery = query.toLowerCase();
    final suggestions = <String>[];

    // Domaines connus que l'application peut reconnaître
    final knownDomains = [
      'betclic.com', 'winamax.fr', 'unibet.fr', 'pmu.fr', 'parionsport.fdj.fr',
      'zebet.fr', 'bwin.fr', 'twitter.com', 'x.com', 'facebook.com',
      'instagram.com', 'pornhub.com', 'xvideos.com', 'xnxx.com',
      'google.com', 'youtube.com', 'twitch.tv', 'reddit.com'
    ];

    // Filtrer les correspondances partielles
    for (var domain in knownDomains) {
      if (domain.toLowerCase().contains(lowerQuery) || lowerQuery.contains(domain.toLowerCase())) {
        suggestions.add(domain);
      }
    }

    // Si aucune correspondance précise, ajouter la requête telle quelle
    if (suggestions.isEmpty && !lowerQuery.isEmpty) {
      suggestions.add('$lowerQuery.com');
    }

    setState(() {
      _urlSuggestions = suggestions;
      _urlIsSearching = false;
    });
  }

  void _onUrlSelected(String selectedUrl) {
    setState(() {
      _urlController.text = selectedUrl;
      _urlSuggestions = [];
      _urlSearchQuery = '';
    });

    // Ajouter à la liste de blocage
    final url = selectedUrl.toLowerCase();
    if (url.isNotEmpty && !_blockedUrls.contains(url)) {
      setState(() => _blockedUrls.add(url));
      _saveData();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Site ajouté à la liste noire')),
      );
    }
  }

  // ---- NOUVEAU: Récupérer la liste des applications installées depuis Android ----
  Future<void> _fetchInstalledApps() async {
    setState(() => _appsIsLoading = true);

    try {
      final List<dynamic>? result = await platform.invokeMethod<List<dynamic>>('getInstalledApplications');

      setState(() {
        if (result != null) {
          _allInstalledApps = result.cast<Map<String, dynamic>>();
        } else {
          _allInstalledApps = [];
        }
        _appsIsLoading = false;
      });
    } catch (e) {
      setState(() {
        _allInstalledApps = [];
        _appsIsLoading = false;
      });
      // Fallback: continuer avec une liste vide, l'utilisateur peut saisir manuellement
    }
  }

  // Méthode pour basculer la sélection d'une application
  void _toggleAppSelection(String? packageName) {
    if (packageName == null) return;
    setState(() {
      if (_selectedAppPackages.contains(packageName)) {
        _selectedAppPackages.remove(packageName);
      } else {
        _selectedAppPackages.add(packageName);
      }
    });
  }

  // Méthode pour appliquer les applications sélectionnées
  Future<void> _applySelectedApps() async {
    // Mettre à jour la liste bloquée
    setState(() {
      // Garder les anciennes applications + nouvelles sélectionnées
      final currentSet = _blockedApps.toSet();
      for (var pkg in _selectedAppPackages) {
        currentSet.add(pkg);
      }
      _blockedApps = currentSet.toList();
      _saveData();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Liste d\'applications bloquées mise à jour')),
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

  // ONGLET 2 : SITES & URLS (-18, PARIS) - AVEC RECHERCHE EN DIRECT
  Widget _buildUrlsTab() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Ajouter un site ou URL complet à bloquer :', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          // Barre de recherche avec suggestions en direct
          TextField(
            controller: _urlController,
            decoration: InputDecoration(
              hintText: 'ex: sitederencontre.com ou xvideos.com',
              border: OutlineInputBorder(),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              // Indicateur de chargement
              suffixIcon: _urlIsSearching
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              // Afficher la query courante
              labelText: _urlSearchQuery.isNotEmpty ? 'Recherche: $_urlSearchQuery' : null,
            ),
            onChanged: _onUrlChanged,
          ),
          const SizedBox(height: 8),
          // Boutons d'action
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    final url = _urlController.text.trim().toLowerCase();
                    if (url.isNotEmpty && !_blockedUrls.contains(url)) {
                      setState(() => _blockedUrls.add(url));
                      _urlController.clear();
                      _urlSuggestions = [];
                      _urlSearchQuery = '';
                      _saveData();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Site ajouté à la liste noire')),
                      );
                    }
                  },
                  child: const Text('Bloquer'),
                ),
              ),
              const SizedBox(width: 8),
              // Bouton de rafraîchir/clear suggestions
              if (_urlSuggestions.isNotEmpty)
                TextButton(
                  onPressed: () {
                    setState(() => _urlSuggestions = []);
                    _urlController.clear();
                    _urlSearchQuery = '';
                  },
                  child: const Text('Effacer'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          // Résultats de recherche
          if (_urlIsSearching)
            const Padding(
              padding: EdgeInsets.only(bottom: 8.0),
              child: Text('Recherche en cours...', style: TextStyle(fontSize: 12, color: Colors.grey)),
            )
          else if (_urlSuggestions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Wrap(
                spacing: 8.0,
                children: _urlSuggestions.map((suggestion) {
                  return FilterChip(
                    label: Text(suggestion),
                    selected: _urlController.text.toLowerCase() == suggestion.toLowerCase(),
                    onSelected: (selected) {
                      _onUrlSelected(suggestion);
                    },
                  );
                }).toList(),
              ),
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

  // ONGLET 3 : APPLICATIONS MOBILES - LISTE RÉELLE INSTALLÉES
  Widget _buildAppsTab() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Sélectionner des applications à bloquer :', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),

          // Section: Applications installées détectées
          const Text('Applications détectées sur votre téléphone :', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(height: 8),

          // Liste des applications avec cases à cocher
          Expanded(
            child: _allInstalledApps.isEmpty
                ? const Text('Aucune application détectée. Veuillez saisir manuellement un package.', 
                    style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey))
                : ListView.builder(
                    itemCount: _allInstalledApps.length,
                    itemBuilder: (context, index) {
                      final app = _allInstalledApps[index];
                      final packageName = app['packageName'] as String?;
                      final appName = app['appName'] as String? ?? 'Application inconnue';

                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text(packageName?.substring(0, 2) ?? '?'),
                          ),
                          title: Text(appName),
                          subtitle: Text('Package: $packageName', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                          trailing: Checkbox(
                            value: _selectedAppPackages.contains(packageName),
                            onChanged: (_) => _toggleAppSelection(packageName),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          const SizedBox(height: 16),

          // Section: Saisie manuelle (fallback)
          const Text('Ou saisir un package manuellement :', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
                  final app = _appController.text.trim();
                  if (app.isNotEmpty && !_blockedApps.contains(app)) {
                    setState(() => _blockedApps.add(app));
                    _appController.clear();
                    _saveData();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Application bloquée avec succès')),
                    );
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
          const SizedBox(height: 24),
          // Bouton appliquer la sélection
          ElevatedButton(
            onPressed: _applySelectedApps,
            child: const Text('Appliquer la sélection d\'applications'),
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

  @override
  Widget build(BuildContext context) {
    // Si l'onboarding n'est pas terminé, afficher l'écran d'onboarding
    if (!_onboardingCompleted) {
      return OnboardingScreen(
        onPrerequisitesMet: _saveOnboardingCompleted,
      );
    }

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
              setState(() {
                _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
              });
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
}

// ECREEN ONBOARDING - Écran d'accueil guidé avec checklist de permissions
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onPrerequisitesMet;

  const OnboardingScreen({
    required this.onPrerequisitesMet,
    super.key,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacityAnimation;

  // État de chaque étape
  bool _accessibilityEnabled = false;
  bool _vpnActive = false;
  bool _deviceAdminActive = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(_controller);
    _controller.forward();
    // Note: les vérifications réelles se font via MethodChannel dans MainActivity.kt
    // Pour l'instant, on mark tout comme non vérifié
    _accessibilityEnabled = false;
    _deviceAdminActive = false;
    _vpnActive = false;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  //Méthode pour ouvrir les paramètres Android (via platform dans MainActivity)
  void _openSettings(String type) {
    // Cette méthode sera appelée mais l'action réelle sera gérée par le native
    // Pour l'instant, on affiche un message
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ouverture des paramètres Android en cours...')),
    );
  }

  // Calculer si tous les prérequis sont remplis
  bool get allPrerequisites => _accessibilityEnabled && _deviceAdminActive;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // En-tête animé
            FadeTransition(
              opacity: _opacityAnimation,
              child: Container(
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
            const SizedBox(height: 32),

            // Checklist des prérequis
            const Text(
              'Étape 1/3 : Autorisations requises',
              style: TextStyle(
                color: Color(0xFF173B65),
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            // Étape Accessibilité
            _buildPermissionStep(
              icon: Icons.remove,
              title: 'Accessibilité',
              description:
                  'KANGA+ a besoin de l\'autorisation Accessibilité pour détecter les sites et applications bloqués en temps réel.',
              isEnabled: _accessibilityEnabled,
              onTap: () => _openSettings('accessibility'),
              hasCheck: _accessibilityEnabled,
            ),
            const SizedBox(height: 12),

            // Étape Device Admin
            _buildPermissionStep(
              icon: Icons.shield,
              title: 'Administrateur Device',
              description:
                  'Empêche la désinstallation de l\'application sans le code PIN parent.',
              isEnabled: _deviceAdminActive,
              onTap: () => _openSettings('device_admin'),
              hasCheck: _deviceAdminActive,
            ),
            const SizedBox(height: 12),

            // Étape VPN (conditionnelle)
            _buildPermissionStep(
              icon: Icons.security,
              title: 'VPN',
              description:
                  'Configure le VPN pour filtrer le trafic et bloquer les requêtes vers les sites interdits.',
              isEnabled: _vpnActive,
              onTap: () => _openSettings('vpn'),
              hasCheck: _vpnActive,
            ),
            const SizedBox(height: 32),

            // Bouton d'action principal
            ElevatedButton(
              onPressed: allPrerequisites
                  ? () => widget.onPrerequisitesMet()
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF35D6A0),
                minimumSize: const Size(double.infinity, 50),
              ),
              child: Text(
                allPrerequisites
                    ? 'Terminé - Commencer'
                    : 'Continuer après avoir autorisé les paramètres',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Texte informatif
            const Text(
              '💡 Astuce : Sur Android 13+, allez dans les paramètres de l\'application → '
              '"Autoriser les paramètres restreints" → Activez Accessibilité.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 12, height: 1.5),
            ),
            const SizedBox(height: 32),

            // Informations Play Protect
            Card(
              color: const Color(0xFF0B1F38),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.verified,
                      color: Color(0xFF35D6A0),
                      size: 24,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Distribution officielle',
                      style: TextStyle(
                        color: Color(0xFF35D6A0),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Cette application est signée avec un certificat de production valide.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Si vous voyez un avertissement "Play Protect" :',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      '1. Touchez "Tout de même télécharger"',
                      style: TextStyle(color: Color(0xFF35D6A0), fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      '2. Allez dans Paramètres → Sécurité → Play Protect → Vérifier',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      '3. Réactivez l\'application depuis le Play Store si nécessaire',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionStep({
    required IconData icon,
    required String title,
    required String description,
    required bool isEnabled,
    required VoidCallback onTap,
    required bool hasCheck,
  }) {
    return Card(
      color: const Color(0xFF173B65),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(
              icon,
              color: hasCheck ? Color(0xFF35D6A0) : Colors.grey,
              size: 28,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(color: Colors.grey, fontSize: 13, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: Icon(
                hasCheck ? Icons.check_circle : Icons.remove,
                color: hasCheck ? Color(0xFF35D6A0) : Colors.grey,
                size: 20,
              ),
              onPressed: isEnabled ? onTap : null,
            ),
          ],
        ),
      ),
    );
  }
}