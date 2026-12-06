# BIOCAD

L'application principale est `biocad.mlapp` (MATLAB App Designer). Elle utilise les fonctions MATLAB de `src/` pour les calculs et de `utils/` pour l'interface et l'environnement. Les images sont dans `Assets/`. Les modèles COMSOL sont dans `models/`, les exemples de statistiques Imaris dans `celldemo_Statistics/` et les résultats dans `simulation/`.

## Démarrage

Ouvrir `biocad.mlapp` avec MATLAB et lancer l'application. Au démarrage, elle ajoute `Assets/`, `utils/` et `src/` au chemin MATLAB. La simulation complète nécessite COMSOL LiveLink, Xyce sous WSL et la configuration MPI décrite dans les guides d'installation.

## Code source de l'application

`docs/reference/biocad.m.txt` est une copie lisible du code MATLAB contenu dans `biocad.mlapp`. Après une modification dans App Designer, l'actualiser depuis l'archive ZIP : extraire le texte de `matlab/document.xml` (élément `w:t`) en UTF-8. Le fichier `.mlapp` reste la source exécutée par MATLAB.

## Organisation du projet

| Emplacement | Rôle | Nécessaire pour lancer BIOCAD ? |
| --- | --- | --- |
| `biocad.mlapp`, `src/`, `utils/`, `Assets/` | Application, calculs, interface et ressources | Oui |
| `models/` | Modèles COMSOL | Le modèle choisi est nécessaire pour simuler |
| `simulation/` | Résultats des études | Les anciens résultats ne sont pas requis ; dossier de sortie utilisé par défaut |
| `simulation/validation/` | Circuits, maillages, CSV, journaux et aperçus des validations | Non, conservés pour traçabilité |
| `tests/` | Tests numériques et interface | Non, utiles au développement |
| `tests/validation/` | Scripts de reproduction des audits et benchmarks | Non |
| `docs/guides/` | Guides d'installation FR/EN | Non à l'exécution |
| `docs/reports/` | Rapports SPICE/FEM et KLU | Non |
| `docs/reference/` | Copie lisible de l'application | Non |
| `celldemo_Statistics/`, `examples/` | Données et étude d'exemple | Non, sauf utilisation de ces exemples |

Les nouveaux fichiers `src/assembleTetAdmittance.m`, `src/seriesSlabImpedance.m`
et `utils/biocadSpiceProfile.m` font partie du code de l'application : les conserver.
L'ancien dossier `audit/` a été réparti dans les emplacements ci-dessus.

Depuis la racine du dépôt, tests MATLAB :
`addpath('src','utils','tests','tests/validation'); testNumerics; testSpiceProfile;`
`validate_simulation` reproduit le contrôle de l'étude de référence.
Le benchmark se lance avec `python tests/validation/benchmark_klu.py` après
`testSpiceProfile`, avec MATLAB et WSL/Xyce disponibles.

## Updates

### Matériaux

Dans l'onglet des matériaux, le milieu de culture est dans un panneau rose et la matrice extracellulaire dans un panneau bleu, chacun avec ses champs de conductivité et de permittivité. Le panneau bleu apparaît quand le modèle COMSOL contient un matériau nommé `Matrix`, `Extracellular matrix` ou `Matrice extracellulaire`. Pour `26_04_02_TiC_elec.mph`, ces matériaux correspondent à `mat3` et `mat4` ; les valeurs saisies sont appliquées au modèle en mémoire avant l'étude. Les champs historiques CM1 et CM2 restent utilisés en interne pour ces deux matériaux.

### Comparaison des résultats

L'onglet `Comparison` compare les impédances SPICE/Xyce (`*.cir.FD.csv`), FEM (`*.fem`) et ANA (`*.ana`) d'un même dossier de simulation. Il charge automatiquement la dernière étude de la session lorsque l'onglet est ouvert. `Last simulation` recharge cette étude ; `Browse...` permet de choisir un autre dossier. Il faut au moins deux méthodes disponibles pour calculer les écarts. La référence et le seuil de divergence sont modifiables ; les exports sont enregistrés dans le sous-dossier `comparison/` du dossier choisi.


### Profil Xyce dans Study

La case SPICE affiche deux lignes cliquables : **SPICE** (mode standard,
sélectionné au démarrage) et **Xyce KLU Optimisation** juste en dessous.
Un seul choix est sélectionné à la fois, sans menu déroulant. Le second
force `TYPE=KLU` dans `LINSOL` et `LINSOL-AC`, et lance Xyce avec un seul
processus. Le réglage MPI est masqué dans ce mode puis restauré lorsqu'on
revient au mode par défaut. Les tolérances, fréquences et sorties sont conservées.
Le profil choisi apparaît dans le bilan et dans le journal si celui-ci est activé.

Ce profil concerne le chemin Xyce 3D actuel ; le générateur 2D historique utilise
encore des commandes SPICE3. KLU est séquentiel : le bénéfice attendu pour les
réseaux RC vient notamment de la suppression du coût MPI, et dépend du circuit.
MPI répartit le travail entre plusieurs processus en mode SPICE standard.
Augmenter leur nombre ne garantit pas un gain : les communications ont un coût.
Pour KLU, le calcul matriciel est séquentiel ; aucun réglage MPI n'est nécessaire.
Mesures et protocole : `docs/reports/XYCE_KLU_2026-12-06.txt`.
Redémarrer BIOCAD après mise à jour pour afficher les deux choix.

## A prévoir

L'étude native du modèle TiC ne produit actuellement qu'un CSV FEM. Elle peut être affichée dans l'onglet FEM, mais une comparaison nécessite aussi une sortie SPICE ou ANA dans un format compatible.
