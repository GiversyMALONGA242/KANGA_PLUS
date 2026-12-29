# KANGA+ - Application de contrôle parental (Mode Fort)

Cette application mobile est conçue pour Android, avec pour objectif de bloquer l'accès aux sites de paris sportifs **et** aux réseaux sociaux (dont X/Twitter) afin de protéger la sobriété numérique.

## 🛡️ Fonctionnalités du Mode Fort

1. **Filtrage DNS / VPN Local (`VpnService`)** : Intercepte et bloque toutes les requêtes vers une liste noire de domaines (Paris sportifs, X, autres).
2. **Surveillance d'applications (`AccessibilityService`)** : Détecte l'ouverture d'applications interdites ou d'URLs dans les navigateurs et ferme/bloque instantanément la page.
3. **Protection Anti-désinstallation** : Utilise les privilèges d'administrateur Android pour empêcher la suppression de l'application sans code PIN.
4. **Code PIN personnalisé** : Définissez votre propre code PIN (haché SHA-256) au premier lancement. Il est indispensable pour désactiver la protection ou modifier les règles.
5. **Mots-clés personnalisés** : Ajoutez en direct n'importe quel mot-clé, URL ou site à bloquer depuis l'interface de l'application.

## 📱 Versions disponibles

- **APK Android** : Fichier d'installation pour tous les téléphones Android. Comporte le verrouillage anti-désinstallation et les services VPN/Accessibilité.
- **PWA / Web** : Une version Progressive Web App est également générée via `flutter build web`. Elle peut être ajoutée à l'écran d'accueil d'iPhone (Safari) et fonctionne avec les mêmes listes de mots-clés bloqués (notez que les services VPN système ne sont pas disponibles sur le web, le blocage se fait au niveau du contenu affiché).

## 🚀 Comment compiler et installer

### Compilation Android (APK) :

1. Installez [Flutter SDK](https://flutter.dev) et [Android Studio](https://developer.android.com).
2. Ouvrez un terminal dans le dossier `bet_blocker`.
3. Lancez les commandes suivantes :
   ```bash
   flutter pub get
   flutter build apk --release
   ```
4. Installez l'APK généré (`build/app/outputs/flutter-apk/app-release.apk`) sur votre téléphone Android.
5. **Première activation :** Allez dans **Paramètres > Accessibilité** > *KANGA+* et activez le service. Acceptez la configuration VPN lorsque le popup apparaît. Définissez votre code PIN lors du premier lancement.

### Version Web / PWA :

1. Assurez-vous d'avoir la dernière version de Flutter.
2. Exécutez `flutter build web`.
3. Les fichiers générés se trouvent dans `build/web/`.
4. Vous pouvez héberger ces fichiers sur n'importe quel serveur web (GitHub Pages, Netlify, etc.) ou les ajouter à l'écran d'accueil d'un iPhone via Safari -> "Partager" -> "Sur l'écran d'accueil".

## 🔧 Personnalisation

- **Ajouter un site/mot-clé** : Ouvrez l'application, tapez le terme dans le champ "Ajouter un site ou mot-clé personnalisé" et validez. Le mot-clé sera sauvegardé localement et transmis au service de filtrage en arrière-plan.
- **Changer le code PIN** : Allez dans les paramètres de l'application et utilisez la fonction de création/modification du PIN (protégée par l'ancien PIN).
- **Icône de l'application** : Les icônes par défaut se trouvent dans `android/app/src/main/res/mipmap-*.png`. Remplacez-les par vos propres icônes (taille 48dp pour le launcher Android).

## ⚠️ Notes importantes

- Sous Android 13+, l'activation des **services d'accessibilité** et du **VPN** est obligatoire via les paramètres système.
- Le bouton "Désinstaller" est grisé tant que l'application possède les droits d'administrateur. Pour les retirer, vous devez d'abord désactiver la protection via le code PIN dans l'application, puis retirer les droits d'administrateur dans les paramètres de sécurité.
- Le blocage sur le navigateur détecte les mots-clés dans le texte affiché ; certains sites utilisant du JavaScript dynamique pourraient partiellement contourner le blocage, mais l'application ferme immédiatement toute application de paris détectée.