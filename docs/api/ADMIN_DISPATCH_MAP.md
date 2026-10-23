# A6.1 — Carte et suivi d’une mission dispatch

19 octobre 2026. Admin Flutter Web, backend commun existant. Entrée : Dispatch → Consulter le dossier → Localisation de la mission.

## Contrats réutilisés

- GET /api/v1/admin/dispatch/jobs/:id/tracking : état INACTIVE, NOT_AUTHORIZED, UNAVAILABLE, STALE ou FRESH. point null pour tous les états autres que FRESH. Point autorisé : driverId, latitude/longitude finies et bornées, recordedAt/expiresAt ISO ; fraîcheur maximale actuelle 90 secondes.
- GET /api/v1/admin/dispatch/jobs/:id/map : imageDataUrl PNG, recordedAt et expiresAt. Carte statique serveur Mapbox déjà existante, 640×360, jeton serveur jamais envoyé au frontend. Consentement/affectation vérifiés avant et après fournisseur, statut de mission actif et cuisine autorisée.

Permission dispatch.read côté client et serveur, ADMIN/STAFF et scope de cuisine conservés. Aucune nouvelle route, migration, enum ni dépendance. Un profil non autorisé ne déclenche pas de requête du panneau. La liste de missions et les actions d’affectation existantes sont conservées.

## Comportement

Chaque ouverture relit le suivi. Hors FRESH : libellé explicite, aucun affichage de coordonnées/carte ni appel fournisseur. La carte est demandée par clic ; pas de requêtes Mapbox périodiques. Le suivi REST seul est relu toutes les 15 secondes et après invalidation du shell ; pause en arrière-plan/démontage/contexte périmé. Pendant une requête de carte, pas de polling concurrent susceptible de conserver une opération UI bloquée.

Réponse PNG bornée à 2 Mio, signature et dimensions maximales vérifiées ; aucune URL réseau externe exécutée dans le navigateur. Les dates de l’image doivent correspondre au point suivi encore frais. Image en mémoire seulement, fit contain pour garder logo et attribution intégrés ; aucune promesse d’itinéraire, de vitesse ou d’ETA. Erreur de décodage affichée. Un changement de position/livreur invalide l’image. Un retrait de consentement est observé au prochain contrôle REST (15 s nominales, plus réseau), pas instantanément garanti ; expiration locale reste active même si le réseau échoue.

Expiration, session/cuisine modifiée, arrière-plan ou fermeture effacent l’image et évincement du cache Flutter. Réponses tardives ignorées par génération. Un détail ouvert sous une ancienne cuisine/session devient inutilisable : fermer puis rouvrir depuis le contexte courant. Une nouvelle mission fournie au widget crée une nouvelle lecture. Aucun GPS du poste administrateur demandé ni collecte introduite.

## États indisponibles

Pas de position : pas de carte. Ancien point : pas de coordonnées présentées comme actuelles. Consentement refusé/livreur inactif : état non autorisé. Backend/fournisseur/configuration en erreur : message explicite et reprise sur clic ; aucun faux fond de carte. Ne jamais copier un jeton serveur dans un dart-define public pour résoudre une erreur.

Preuves et réserve réelle : testing/ADMIN_A6_DISPATCH_MAP_2026-10-19.md. Le contrôle Mapbox réel unique est en échec 502 ; rendu fournisseur et parcours navigateur complet restent ouverts. Les doubles de tests ne sont jamais annoncés comme cartes opérationnelles.
