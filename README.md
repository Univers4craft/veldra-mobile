# Veldra pour mobile

Application mobile officielle de [Veldra](https://veldra.cc), pour Android (et iOS en installation manuelle).

L'application parle uniquement au site, par son API mobile. Elle ne contient aucun secret : tout ce qui compte (droits, limites, points, jeux) est décidé par le serveur.

## Ce que fait l'application

| Section | État |
|---|---|
| Connexion (pseudo, mot de passe, code secret) | ✅ |
| Chat, avec ses salons, réactions, signalements | ✅ |
| Compte : statistiques, appareils connectés, déconnexion | ✅ |
| Accueil : dernières sorties et messages privés | 🔜 |
| Forum, torrents, favoris | 🔜 |
| Mini-jeux avec bonus de chance mobile | 🔜 |

## Installer sur Android

1. Ouvrez la page [Releases](../../releases/latest) depuis votre téléphone.
2. Téléchargez le fichier `veldra-X.Y.Z.apk`.
3. Ouvrez-le. Android demande d'autoriser l'installation depuis votre navigateur : acceptez pour cette fois.
4. Pour une mise à jour, installez la nouvelle version par-dessus : vos données sont conservées.

Le fichier `SHA256SUMS` de chaque version permet de vérifier que l'APK n'a pas été modifié :

```bash
sha256sum -c SHA256SUMS --ignore-missing
```

Android 7.0 ou plus récent est nécessaire.

## Et sur iPhone ?

Publier sur l'App Store demande un compte développeur Apple payant, que le projet n'a pas. Chaque version contient donc une IPA **non signée** (`veldra-X.Y.Z-non-signee.ipa`) qu'on peut installer soi-même avec un outil de sideloading comme AltStore ou Sideloadly, avec un identifiant Apple gratuit. Dans ce cas, iOS demande de réinstaller l'application tous les 7 jours.

## Sécurité et vie privée

- **Connexion** : les trois mêmes facteurs que sur le site, avec les mêmes protections (blocage après plusieurs échecs, maintenance). Le site délivre alors un jeton de session propre à l'application.
- **Stockage** : seul ce jeton est conservé, dans le stockage chiffré du téléphone (Keystore Android, Trousseau iOS). Le mot de passe et le code secret ne sont jamais enregistrés.
- **Révocation** : le jeton expire au bout de 30 jours. Vous pouvez déconnecter un appareil depuis l'onglet Compte. Changer de mot de passe ou de code secret sur le site déconnecte tous les téléphones.
- **Portée** : ce jeton ne sert qu'à l'application. Un jeton d'API personnel (pour Radarr, Sonarr…) ne peut ni écrire dans le chat ni jouer, et inversement.
- **Aucun pistage** : pas de statistiques d'usage, pas de publicité, pas de service tiers. L'application ne contacte que veldra.cc.

## Les jeux et le bonus mobile

Les mini-jeux arriveront dans une prochaine version, avec des chances de gain légèrement meilleures que sur le web. Ce bonus est calculé **par le serveur**, d'après la session mobile, jamais par l'application : la modifier ne change rien. Son réglage est public et visible dans le code du site.

## Développer

Prérequis : Flutter 3.50 ou plus récent.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Pour pointer vers une copie locale du site plutôt que veldra.cc :

```bash
flutter run --dart-define=VELDRA_URL=http://10.0.2.2:8080
```

L'API utilisée est décrite dans le dépôt du site, fichier `docs/api-mobile.md`.

### Organisation du code

```
lib/
  api/        client HTTP, modèles et accès au chat
  state/      état de connexion (jeton dans le stockage chiffré)
  screens/    écrans : connexion, chat, compte…
  widgets/    composants réutilisables
```

## Publier une version

1. Mettre à jour `version:` dans `pubspec.yaml` (par exemple `1.1.0+2` : le nombre après `+` doit augmenter à chaque version).
2. Créer et pousser l'étiquette correspondante : `git tag v1.1.0 && git push origin v1.1.0`.
3. GitHub Actions compile l'APK signé et l'IPA non signée, puis crée la version avec les empreintes.

La clé de signature Android est stockée dans les secrets du dépôt (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`). Elle doit rester la même d'une version à l'autre, sinon Android refuse la mise à jour.

## Licence

GPL v3, comme le site. Voir [LICENSE](LICENSE).
