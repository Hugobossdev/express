# Dépendances entre options — Core, Express et Admin

Date : 20 octobre 2026. Contrat additionnel, non déployé par ce lot.

## Contrat

Chaque option de `modifierGroups` peut déclarer `requiresOptionIds: string[]`. Champ absent ou tableau vide : aucune dépendance, comportement antérieur conservé. Toutes les références doivent être des identifiants d’options du même produit (sémantique ET, pas OU). Les IDs sont uniques dans le produit. Exemple :

```json
{"id":"extra_sauce","label":"Sauce supplémentaire","priceDelta":100,"available":true,"allergens":[],"incompatibleWith":[],"requiresOptionIds":["rice_base"]}
```

L’Admin DTO accepte au maximum 50 références uniques non nulles au format d’identifiant existant. La validation du catalogue refuse les références inconnues, cycles, incompatibilités dans la fermeture transitive et dépassements de maximum de groupe imposés par les dépendances. La disponibilité peut changer : une option requise indisponible rend la composition impossible jusqu’au changement de sélection ou du catalogue.

Core utilise la configuration du catalogue dans `priceLine`, jamais une déclaration du client. Un prérequis manquant est refusé en HTTP 400 ; un format de dépendances corrompu dans le catalogue en 409. Les prix et disponibilités de toutes les options retenues restent revalidés. Les chemins appelant ce calcul (validation, devis, commande/recommandation selon leurs contrats existants) bénéficient de cette règle commune.

## Interfaces

Express décode et sérialise le champ, affiche les noms des choix requis, permet de parcourir les étapes suivantes pour les choisir, et bloque l’ajout final s’ils manquent. Aucun supplément n’est ajouté automatiquement. Retirer un prérequis laisse le choix dépendant visible mais invalide jusqu’à correction ; aucun choix n’est supprimé silencieusement.

Admin conserve le champ et propose les cases « Choix requis (tous) » dans l’éditeur existant. Les contrôles de permission, version et idempotence sont conservés. Retirer une option/un groupe retire ses liens entrants ; le bouton le signale et la sauvegarde reste soumise aux validations serveur. Dely consomme les snapshots commandés sans nouveau champ ni traitement.

## Compatibilité et livraison

Aucune table ni migration : stockage JSON `modifierGroups` existant. OpenAPI régénéré dans `packages/api-contracts/core.openapi.json`. Déployer Core avant d’activer des dépendances dans un catalogue, puis Express/Admin. Un ancien client peut ignorer l’indication, mais Core refuse une composition incomplète. Aucun catalogue réel n’a été modifié dans ce lot.

Ne pas revenir à une version Core ignorant les dépendances tant que des produits les utilisent : conserver le validateur serveur ou retirer explicitement ces règles via une modification de catalogue autorisée et auditée avant ce retour. Aucune suppression automatique de données ni script de migration n’est nécessaire.

## Preuves et limites

Tests Core : refus de prérequis manquant malgré payload client, calcul valide, indisponibilité, format corrompu, DTO optionnel/null/doublons, références/cycles/incompatibilités/limites. Express : décodage HTTP, roundtrip, dépendance située à une étape suivante, retrait de prérequis et disponibilité. Admin : conservation dans le payload de configuration et conflit de version existant.

Pas de test PostgreSQL live ni de déploiement. Le validateur n’est pas un solveur général de toutes les combinaisons de groupes obligatoires ; les contraintes sont revalidées pour la composition effectivement sélectionnée.
