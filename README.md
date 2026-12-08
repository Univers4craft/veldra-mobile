# Veldra pour mobile

Application mobile officielle de [Veldra](https://veldra.cc), pour Android (et iOS en installation manuelle).

L'application parle uniquement au site, par son API mobile. Elle ne contient aucun secret : tout ce qui compte (droits, limites, points, jeux) est décidé par le serveur.

## Ce que fait l'application

| Section | État |
|---|---|
| Connexion (pseudo, mot de passe, code secret), par QR code, « se souvenir de moi », empreinte | ✅ |
| Suivi du seed : Hit & Run en cours et temps de seed restant | ✅ |
| Thème clair ou sombre, taille du texte | ✅ |
| Accueil : dernières sorties, exclusivités, messages non lus | ✅ |
| Torrents : recherche, catégories, fiches, NFO, captures, téléchargement du .torrent, commentaires (réponses, votes), favoris | ✅ |
| Chat en temps réel (une seconde, comme le site) : salons, répondre, citer, réactions, mentions, signalements, silence, modération (boutons visibles sous chaque message) | ✅ |
| Forum : lecture, répondre, citer, réactions (J’aime, Utile, Merci), modification, meilleure réponse, signalement, suivi, recherche, modération | ✅ |
| Messagerie privée et groupes : recherche, épingler, archiver, non lu, renommer, membres, modifier, citer, signaler | ✅ |
| Mini-jeux, dont Mines et Tower, avec bonus de chance mobile | ✅ |
| Roue de la fortune quotidienne et succès, exclusifs à l'application | ✅ |
| Tablettes, grands écrans et écrans pliants (Galaxy Fold…) | ✅ |
| Signaler un bug depuis l'application | ✅ |
| Notifications sur le téléphone, réglables type par type (dont « tout le forum », exclusif à l'application) | ✅ |
| Administration pour l'équipe : torrents à valider (avec tout ce que l'auteur a fourni : description, NFO, attributs, captures, fichiers), signalements, avertissements, membres, chat du staff, annonces, paramètres | ✅ |
| Mises à jour depuis l'application | ✅ |

## Installer sur Android

1. Ouvrez la page [Releases](../../releases/latest) depuis votre téléphone.
2. Téléchargez le fichier `veldra-X.Y.Z.apk`.
3. Ouvrez-le. Android demande d'autoriser l'installation depuis votre navigateur : acceptez pour cette fois.
4. Ensuite, l'application se met à jour toute seule : à chaque nouvelle version publiée ici, elle la propose au démarrage (ou depuis Compte → « Rechercher une mise à jour »). Android demande une fois l'autorisation d'installer des applications depuis Veldra, puis confirme chaque installation. Vos données sont conservées.

Le fichier `SHA256SUMS` de chaque version permet de vérifier que l'APK n'a pas été modifié :

```bash
sha256sum -c SHA256SUMS --ignore-missing
```

Android 7.0 ou plus récent est nécessaire.

## Et sur iPhone ?

Publier sur l'App Store demande un compte développeur Apple payant, que le projet n'a pas. Chaque version contient donc une IPA **non signée** (`veldra-X.Y.Z-non-signee.ipa`) qu'on peut installer soi-même avec un outil de sideloading comme AltStore ou Sideloadly, avec un identifiant Apple gratuit. Dans ce cas, iOS demande de réinstaller l'application tous les 7 jours.

## Se connecter par QR code

Sur le site, ouvrez **Paramètres → Accès**, section « Se connecter avec mon QR code », et confirmez votre code secret. Dans l'application, touchez **Scanner mon QR code** sur l'écran de connexion et visez le QR code. L'application affiche le pseudo du compte et demande confirmation. Le QR code ne sert qu'une fois et expire au bout de 2 minutes. Le scan se fait sur le téléphone, sans service en ligne.

## Sécurité et vie privée

- **Connexion** : les trois mêmes facteurs que sur le site, avec les mêmes protections (blocage après plusieurs échecs, maintenance). Le site délivre alors un jeton de session propre à l'application.
- **Stockage** : avec « Se souvenir de moi », le jeton est conservé dans le stockage chiffré du téléphone (Keystore Android, Trousseau iOS) ; sans, il disparaît à la fermeture. Le mot de passe et le code secret ne sont enregistrés que si vous cochez « Enregistrer mes identifiants », dans ce même stockage chiffré, et peuvent être effacés depuis l'onglet Compte.
- **Empreinte** : une fois activée, elle déverrouille l'application au démarrage et permet de se reconnecter avec les identifiants enregistrés. L'empreinte reste sur le téléphone : ni l'application ni le site n'y ont accès.
- **Révocation** : le jeton expire au bout de 30 jours. Vous pouvez déconnecter un appareil depuis l'onglet Compte. Changer de mot de passe ou de code secret sur le site déconnecte tous les téléphones.
- **Portée** : ce jeton ne sert qu'à l'application. Un jeton d'API personnel (pour Radarr, Sonarr…) ne peut ni écrire dans le chat ni jouer, et inversement.
- **Mises à jour vérifiées** : l'APK téléchargé n'est installé que si son empreinte SHA-256 correspond au fichier `SHA256SUMS` de la version, et Android refuse toute version qui ne porte pas la même signature.
- **Aucun pistage** : pas de statistiques d'usage, pas de publicité, pas de service tiers. L'application contacte veldra.cc, et GitHub uniquement pour vérifier et télécharger les mises à jour.

## Notifications

L'application vérifie elle-même ce qui est nouveau sur veldra.cc, en arrière-plan (toutes les 15 minutes au minimum, c'est la limite d'Android) et à chaque ouverture. Aucun service tiers (comme Firebase) ne reçoit vos notifications. Toucher une notification ouvre directement l'écran concerné (torrent, conversation, sujet, salon du chat, file de validation…). Quand l'application est ouverte, les nouvelles (dont les mentions dans le chat) arrivent en une demi-minute. Chaque type d'alerte se règle dans Menu → Paramètres. Si Android n'autorise pas les notifications de Veldra, elles apparaissent désactivées ; les activer demande l'autorisation au téléphone.

## Roue de la fortune et succès

Menu → **Roue du jour** : un tour gratuit par jour, pour des points bonus, de l'upload offert ou un freeleech personnel de 24 h. C'est le site qui tire la case, avec des probabilités publiques affichées sous la roue ; l'application ne fait qu'afficher le résultat. Menu → **Succès** liste les succès qu'on ne peut obtenir que dans l'application (première connexion par QR code, 10 réactions dans le chat, 7 jours de roue d'affilée…). Ils apparaissent sur le profil du site.

## Tablettes et écrans pliants

Sur un écran large (tablette, Galaxy Fold déplié), la barre du bas devient un rail sur le côté et la messagerie s'affiche en deux volets. Plier ou déplier le téléphone réorganise l'écran à chaud, sans perdre ce qui est ouvert ; en posture « livre », les deux volets s'arrêtent au pli.

## Signaler un bug

Menu → **Signaler un bug** : le rapport devient une issue publique dans ce dépôt. L'application l'envoie au site, qui crée l'issue avec son propre jeton : aucun jeton GitHub n'est dans l'application. Le pseudo n'y figure pas, et adresses IP, e-mails, jetons et passkeys sont masqués (par l'application, puis par le site). Le journal technique joint est facultatif.

## Rapidité

Les listes (accueil, torrents, forum, jeux, chat) s'affichent tout de suite avec la dernière version connue pendant que la nouvelle arrive, et les affiches déjà vues ne sont pas retéléchargées. Ce cache reste dans le dossier privé de l'application et est effacé à la déconnexion ; les messages privés n'y entrent pas.

## Se connecter au site avec le téléphone

Sur la page de connexion du site, choisissez « Se connecter avec mon téléphone » (la fonction s'active dans Paramètres → Sécurité). Dans l'application, ouvrez Menu → **Connexion au site** (ou l'onglet Compte) et visez le QR code. L'application demande de confirmer que c'est bien vous qui avez affiché ce code, et de recopier le nombre à 2 chiffres indiqué sous le QR code. N'approuvez jamais un QR code que quelqu'un vous a envoyé : il ouvrirait votre compte sur son écran.

## Administration

Les membres de l'équipe retrouvent l'administration du site dans Menu → Administration. Le code de l'application étant public, c'est le serveur qui protège tout : à chaque action, il revérifie la session, la permission exacte du compte, et demande le code à 6 chiffres de votre application d'authentification (double authentification, valable 15 minutes, pour ce seul téléphone). La double authentification doit donc être activée sur le site (Paramètres → Sécurité → Double authentification) ; sans elle, l'application explique comment faire. Après 5 codes faux, la session est fermée. La console du propriétaire, la maintenance et le déploiement restent réservés au site.

## Les jeux et le bonus mobile

Les mini-jeux se jouent avec vos points bonus, comme sur le site. Depuis l'application, certains jeux ont une **seconde chance** : une partie entièrement perdue peut être rejouée gratuitement, une fois. Le pourcentage s'affiche sur chaque jeu concerné.

Ce bonus est calculé **par le serveur**, d'après la session de l'application, jamais par l'application elle-même : la modifier ne change rien. Il est plafonné jeu par jeu pour qu'aucun jeu ne devienne rentable. La règle complète est publique, dans le dépôt du site (`docs/api-mobile.md`, classe `MobileGameBonus`).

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
  api/        client HTTP, modèles, chat, contenus et jeux
  state/      état de connexion (jeton dans le stockage chiffré)
  screens/    écrans : connexion, accueil, chat, forum, torrents, jeux…
  update/     recherche et installation des mises à jour
  widgets/    composants réutilisables
```

## Publier une version

1. Mettre à jour `version:` dans `pubspec.yaml` (par exemple `1.1.0+2` : le nombre après `+` doit augmenter à chaque version).
2. Créer et pousser l'étiquette correspondante : `git tag v1.1.0 && git push origin v1.1.0`.
3. GitHub Actions compile l'APK signé et l'IPA non signée, puis crée la version avec les empreintes.

La clé de signature Android est stockée dans les secrets du dépôt (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`). Elle doit rester la même d'une version à l'autre, sinon Android refuse la mise à jour.

## Licence

GPL v3, comme le site. Voir [LICENSE](LICENSE).
