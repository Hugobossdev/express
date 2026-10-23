# Vérification d’une commande commune aux trois clients Flutter

Périmètre : tranche du lot 2, frontières HTTP des applications existantes. Aucun nouveau service métier ni contrat parallèle.

Depuis `backend/` :

```powershell
npm run test:flutter-order
```

Prérequis : dépendances backend et Flutter déjà installées dans les trois projets ; SDK Flutter disponible (`FLUTTER_ROOT`, ou `C:\flutter` sous Windows) ; PostgreSQL local 5434 et Redis 6380 selon le lanceur plateforme. Cette commande compile le backend, applique les migrations dans `miadounou_platform_test`, puis exécute le parcours plateforme existant. Elle ne réinitialise pas la base de développement. Les fixtures du parcours sont supprimées par son nettoyage habituel, y compris en cas d’échec Flutter.

Après la remise et avant la réservation d’un règlement, le backend reste ouvert sur une adresse loopback et lance les trois tests `test_live/shared_order_test.dart` en série. Les jetons synthétiques sont transmis dans l’environnement des processus, jamais dans les arguments ni un fichier de rapport. Une erreur ou l’absence du SDK fait échouer le test ; aucun succès par ignorance automatique. Le délai par processus est limité à quatre minutes.

Les trois tests utilisent les classes de production : `HttpOrderRepository` Express, `AdminApiClient` Admin et `DelyApi` Dely. Ils relisent les mêmes identifiants de commande et de livraison. Express et Admin vérifient le montant serveur, le paiement confirmé, la livraison terminée, les articles et l’absence de doublon dans leur liste. Admin vérifie aussi la complétion métier. Dely vérifie le livreur, la sortie des missions actives et l’unique gain de 500 XOF, encore disponible avant demande de règlement.

Le parcours préalable exerce HTTP, PostgreSQL et Redis, avec paiement mock signé et approbation livreur préparée comme fixture. Les lectures Flutter ajoutent une preuve de compatibilité du décodage et des repositories réellement employés par les écrans. Elles ne réalisent ni clics dans les interfaces, ni authentification mobile interactive, ni paiement externe, ni navigation GPS, ni redémarrage physique. Les trois fichiers sont hors de `test/` pour ne pas exiger des secrets ou services dans les suites unitaires ordinaires.

La recette visuelle Express → Admin → Dely, les variantes non couvertes du plan et les essais Android/iOS restent à réaliser séparément. Les résultats effectifs de cette commande figurent dans `PROJECT_STATE.md` après chaque exécution rapportée.

## Recette des écrans encore à exécuter

Utiliser des comptes synthétiques et un environnement de test identifié ; relever un seul `orderId` et le `deliveryId` associé. Ne pas saisir de coordonnées de paiement réelles.

| Étape | Action dans l’interface | Preuve à relever |
|---|---|---|
| Admin | Publier un produit puis consulter le catalogue Express | Même produit/configuration et prix serveur |
| Express | Choisir une adresse éligible, composer et commander | Devis, commande, total XOF, états initiaux |
| Paiement de test | Confirmer côté serveur puis actualiser Express/Admin | Une confirmation, une commande, un ticket |
| Admin | Préparer puis déclarer prête avec les actions actuelles | Même commande et stock consommé une fois ; le KDS détaillé reste au lot 3 |
| Admin / Dely | Proposer, accepter puis retirer avec preuve | Affectation unique et bon colis |
| Dely / Express | Arriver et remettre avec code valide | Livraison terminée dans les trois écrans ; une écriture de gain |
| Express | Interrompre une tentative sur appareil, relancer et se reconnecter | Reprise explicite, aucune seconde commande ni second paiement |

Les erreurs, pertes réseau, refus de preuve, changements de compte/cuisine et variantes du plan doivent faire l’objet de résultats séparés. Cette liste est une procédure à suivre, pas une recette déjà exécutée.
