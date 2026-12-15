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
font partie du code de l'application : les conserver.
L'ancien dossier `audit/` a été réparti dans les emplacements ci-dessus.

Depuis la racine du dépôt, tests MATLAB :
`addpath('src','utils','tests','tests/validation'); testNumerics; testStudyUI;`
`validate_simulation` reproduit le contrôle de l'étude de référence.

## Updates

### Matériaux

Dans l'onglet des matériaux, le milieu de culture est dans un panneau rose et la matrice extracellulaire dans un panneau bleu, chacun avec ses champs de conductivité et de permittivité. Le panneau bleu apparaît quand le modèle COMSOL contient un matériau nommé `Matrix`, `Extracellular matrix` ou `Matrice extracellulaire`. Pour `26_04_02_TiC_elec.mph`, ces matériaux correspondent à `mat3` et `mat4` ; les valeurs saisies sont appliquées au modèle en mémoire avant l'étude. Les champs historiques CM1 et CM2 restent utilisés en interne pour ces deux matériaux.

### Comparaison des résultats

L'onglet `Comparison` compare les impédances SPICE/Xyce (`*.cir.FD.csv`), FEM (`*.fem`) et ANA (`*.ana`) d'un même dossier de simulation. Il charge automatiquement la dernière étude de la session lorsque l'onglet est ouvert. `Last simulation` recharge cette étude ; `Browse...` permet de choisir un autre dossier. Il faut au moins deux méthodes disponibles pour calculer les écarts. La référence et le seuil de divergence sont modifiables ; les exports sont enregistrés dans le sous-dossier `comparison/` du dossier choisi.


### Xyce et analyse 3D

Les études 3D à deux électrodes utilisent les matériaux réellement affectés
aux domaines COMSOL et conservent les électrodes flottantes équipotentielles.
Les champs sont quadratiques pour les géométries générales ; les empilements
plans vérifiés gardent les éléments linéaires, exacts pour ce cas.

Le réseau RC est réduit par projection passive. Sa réponse est contrôlée
contre le réseau complet à **chaque fréquence demandée**, avec une tolérance
relative de 0,05 %. Xyce résout ensuite le petit circuit RC équivalent avec
le nombre de processus MPI sélectionné dans Study (circuits réduits et complets).
Les cartes de potentiel viennent du réseau spatial complet et sont conservées
dans `*.fields.mat`, séparément des résultats Xyce du circuit réduit.

Le sélecteur **MATLAB workers** est indépendant de **Parallel processes (SPICE)**.
Il utilise Parallel Computing Toolbox pour distribuer les fréquences. Sa limite
est la moitié de la RAM totale nominale, à raison de 4 Gio réservés par worker :
16 Gio → 2 workers, 32 Gio → 4, 64 Gio → 8, dans la limite des cœurs CPU.
La RAM visible par Windows est arrondie au Gio supérieur pour tenir compte de
la mémoire réservée au matériel. Ce budget de planification n'est pas une
limite mémoire imposée par le système d'exploitation à chaque processus.
Sans toolbox, ou en cas d'échec du pool, le calcul reprend séquentiellement
avec la raison affichée. Les temps de démarrage, résolutions, réduction et
export sont distingués dans le rapport de fin d'étude.

FEM et SPICE utilisent le même maillage et la même liste de fréquences.
Un maillage invalide est raffiné avant le calcul ; le maillage FEM n'est plus
reconstruit avec d'autres réglages avant SPICE. Les coûts FEM, réduction et
Xyce sont enregistrés séparément.

### ANA : deux méthodes explicitement distinguées

- **Couches planes vérifiées** : formule analytique exacte des couches en
  série, avec exclusion des domaines d'électrodes idéales.
- **TiC et géométries générales** : réponse **semi-analytique modale RC**,
  calculée par une somme de termes `r/(s+p)`. Elle partage la discrétisation
  spatiale de SPICE ; FEM reste la référence indépendante. L'interface et
  `*.ana_status.json` indiquent cette distinction.

L'ancienne plaque homogène obtenue par moyenne des matériaux n'est plus
utilisée comme référence ANA. L'accord entre méthodes ne constitue pas,
à lui seul, une étude de convergence du maillage vers le milieu continu.

### Vérification

Depuis la racine du dépôt, sans serveur COMSOL :
```matlab
addpath('src','utils','tests');
testReducedNetwork;
testQuadraticAssembly;
testAnalyticalIO;
testNumerics;
testAssemblyEquivalence;
testStudyUI;
testImpedancePlots;
```
Validation indépendante COMSOL/Xyce sur 73 fréquences (100 Hz à 10 GHz) :
```matlab
addpath('tests/validation');
validateElectricalAgreement('TiC',9,9,2);
```
Le niveau demandé 9 est raffiné si COMSOL ne peut pas produire un maillage
électrique valide. Les fichiers MPH d'origine ne sont pas sauvegardés.
Pour rejouer le circuit corrigé sur le maillage et les matériaux archivés de
Case 3.2, avec sa référence FEM déjà calculée :
```matlab
validateReducedSnapshot(fullfile(pwd,'simulation','validation', ...
    'Case_3_2_level5_9ppd'),'Case_3_2');
```
Les sorties de validation sont distinctes des anciennes études utilisateur.
