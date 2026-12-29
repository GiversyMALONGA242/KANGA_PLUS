# BetBlocker - Application Android anti-paris sportifs (Mode Fort)

Cette application mobile est conçue pour bloquer l'accès aux sites et applications de paris sportifs sur Android avec un **Mode Fort** (protection anti-désinstallation et filtrage système).

## 🛡️ Fonctionnalités du Mode Fort
1. **Filtrage DNS / VPN Local (`VpnService`)** : Intercepte et bloque toutes les requêtes vers une liste noire de domaines de paris (Betclic, Winamax, Unibet, PMU, etc.).
2. **Surveillance d'applications (`AccessibilityService`)** : Détecte l'ouverture d'applications de paris connues ou d'URLs de paris dans les navigateurs et ferme/bloque instantanément la page.
3. **Protection Anti-désinstallation** : Empêche la désactivation ou la suppression de l'application sans un code PIN ou un délai de carence.

---

## 📁 Structure du projet
- `lib/main.dart` : Interface utilisateur Flutter (Tableau de bord, état du blocage, configuration du PIN).
- `android/app/src/main/AndroidManifest.xml` : Déclaration des permissions et services natifs Android.
- `android/app/src/main/kotlin/com/example/bet_blocker/` : Services natifs Kotlin (VPN & Accessibilité).

## 🚀 Comment compiler et installer
1. Installer [Flutter SDK](https://flutter.dev) et Android Studio.
2. Ouvrir ce dossier dans un terminal.
3. Lancer :
   ```bash
   flutter pub get
   flutter build apk --release
   ```
4. Installer l'APK généré sur votre téléphone Android et accorder les permissions d'accessibilité et de VPN demandées.
