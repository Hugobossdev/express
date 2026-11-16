> Décision du 17 octobre 2026 : l'interface officielle est Flutter Web dans admin/, connectée directement au Core API NestJS. Les descriptions et lots Next.js/BFF ci-dessous sont historiques et ne doivent pas recréer admin-web/. Voir [ADR 0002](../decisions/0002-admin-flutter-web.md) et [le guide Flutter](../../admin/README.md). Les contrats backend restent applicables.

# L08 — Dispatch et livreurs Admin

Date : 17 octobre 2026. Périmètre : Next.js Admin et Core API mutualisée ; Dely conserve ses confirmations terrain.

## Contrats réutilisés

Les listes restent des tableaux paginés par `limit`/`offset` : `GET /api/v1/admin/dispatch/jobs`, `jobs/:id/offers` et `/admin/drivers`. L’interface demande 26 lignes, affiche 25 et utilise la suivante pour activer la page suivante. La limite serveur existante de 100 est conservée. Les missions proposées (`OFFERED`) sont distinctes des missions attribuées (`ASSIGNED`). Les machines à états et la rémunération prévue existantes restent inchangées.

L’offre, l’attribution et le transfert motivé utilisent les intentions persistées du lot L05 : préparation avec UUID et contenu immuable, lecture du contenu enregistré, exécution avec la même clé et récupération du résultat après incident réseau ou rechargement. La liste des intentions est paginée et filtrée par acteur/périmètre côté serveur. Le filtre optionnel `operationGroup=dispatch` sélectionne les trois opérations dispatch avant pagination et contrôles par ressource, avec permission `dispatch.write` ; les anciennes opérations d’autres modules devenues interdites ne bloquent pas cette vue et ne sont pas exposées. Sans ce filtre, le contrat antérieur reste conservé. Aucun nouvel état local de commande ne fait autorité. L’expiration manuelle des offres ne force aucune attribution. La sélection d’une cuisine est obligatoire pour les mutations dans l’interface.

## Lectures ajoutées

- `GET /admin/dispatch/jobs/:id?limit&offset` : projection sans secrets de preuve, trois états de commande/paiement/production et incidents paginés. Permission `dispatch.read`, cuisine vérifiée côté serveur.
- `GET /admin/dispatch/jobs/:id/tracking` : `FRESH`, `STALE`, `INACTIVE`, `NOT_AUTHORIZED` ou `UNAVAILABLE`. Coordonnées uniquement pour `FRESH` ; mission active, livreur courant actif et approuvé, consentement présent et âge strictement inférieur à 90 secondes. Les points futurs sont refusés. Aucun historique ou point d’un ancien livreur n’est exposé.
- `GET /admin/dispatch/jobs/:id/map` : image PNG Google Maps encodée en URL de données, date du point et expiration. Même autorisation GPS revérifiée après l’appel prestataire ; aucun clé Google Maps dans le navigateur. Quota cartographique existant de 40 requêtes/minute/acteur, délai de 6 secondes, taille maximale de 2 Mio et absence de cache HTTP.
- `GET /admin/drivers/:id?limit&offset&kitchenId` : dossier et historique paginé limité à la cuisine demandée. Rôle ADMIN et permission `drivers.read`. Le rôle STAFF ne reçoit pas de nouvel accès global aux dossiers.
- `GET /admin/drivers/:driverId/documents/:fileId/download-url` : rôle ADMIN et permission `drivers.write`. Le fichier doit appartenir au livreur, figurer dans son dossier et être vérifié. Signature S3 de 120 secondes, disposition téléchargement ; aucun objet n’est rendu public.

Les schémas OpenAPI sont exportés depuis Nest puis les types Next générés dans `packages/api-contracts/`. Aucun changement de table, migration, statut métier ou endpoint mobile.

## Carte et confidentialité

La carte est un instantané ponctuel ; pas de collecte GPS du navigateur Admin ni de simulation de déplacement. Elle utilise le `GOOGLE_MAPS_SERVER_API_KEY` déjà configuré dans Core. Sans configuration ou position fraîche, l’erreur est explicite et aucun point fictif n’est affiché. Logo et attribution Google Maps restent inclus, conformément à la [documentation Maps Static API](https://developers.google.com/maps/documentation/maps-static/overview). Les coordonnées sont envoyées à Google Maps uniquement sur demande de carte. Le navigateur ne contacte pas directement le prestataire.

À la perte de visibilité, au changement de sélection/périmètre, à la déconnexion ou à l’expiration du point, l’interface efface la position et l’image. L’actualisation d’une mission relit l’autorisation. Une erreur GPS supprime les coordonnées affichées. Les justificatifs utilisent le stockage privé existant ; l’ouverture d’un lien signé ne garantit pas le succès du téléchargement si le stockage est indisponible.

## Frontières opérationnelles

Admin peut proposer/attribuer/réattribuer avant retrait, consulter les incidents, approuver/refuser une candidature avec motif et émettre le code de retrait existant. Admin ne marque jamais une mission retirée ou livrée à la place de Dely. Le code de retrait existant est à usage unique jusqu’au retrait, au transfert ou à sa régénération ; il n’a pas de nouvelle durée de validité inventée par l’interface.

Le script `backend/scripts/verify-driver-dispatch.cjs` crée une base PostgreSQL locale isolée, applique les migrations adoptées et exécute la concurrence d’attribution/acceptation, le transfert audité, le retrait avec preuve, la remise et le refus des preuves incorrectes. Il supprime uniquement sa base au nom validé. Les tests navigateur utilisent un Core HTTP explicitement synthétique ; ils ne constituent pas une recette terrain des applications mobiles ou du prestataire Google Maps.

> Mise à jour du 2026-11-15 : `GET /admin/dispatch/jobs/:id/map` (image fixe) est supprimée. La fiche livraison dessine sur des tuiles Google le point renvoyé par `jobs/:id/tracking`, et `GET /admin/dispatch/map` fournit la carte d’ensemble. Voir `GOOGLE_MAPS.md`.
