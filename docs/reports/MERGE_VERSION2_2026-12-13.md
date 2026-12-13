# Intégration des sorties de la version 2

Les calculs de production restent dans `src/`, les contrôles d'interface dans
`utils/`. Les fichiers de `src_version2/` sont conservés comme références et
ne sont pas chargés par l'application principale.

## Corrections

- Suppression du bloc dupliqué hors de `SolANA3D` et réparation des blocs
  déplacés dans `biocadProbeUI` lors de la fusion.
- Construction de `nodeMap` avant le contrôle des sondes SPICE.
- Résolution des sondes à partir de la paire d'électrodes effectivement
  sélectionnée ; remise à zéro de leur état à chaque étude.
- Export FEM des sondes avec le courant du terminal, sans dépendance à des
  coordonnées d'électrodes non initialisées. Export prévu aussi pour le
  parcours FEM natif.
- ANA des sondes : intégration des portions de couches réellement traversées
  dans les géométries planes vérifiées, avec leurs propriétés matérielles.
- Onglet des sondes intégré aux parcours d'étude normal et natif.

La mesure entre électrodes reste la sélection par défaut et conserve la
réduction RC rapide. Une sélection de sondes utilise le circuit spatial
complet : le modèle réduit à un seul port ne certifie pas cette mesure de
transfert. Cette option peut donc être sensiblement plus lente. Pour une
géométrie non plane sans modèle modal disponible, ANA reste explicitement
indisponible plutôt que de présenter une formule homogène incorrecte.

## Vérifications effectuées

- Analyse syntaxique de tous les fichiers MATLAB de `src/` et `utils/`.
- Tests : `testAnalyticalIO`, `testReducedNetwork`, `testQuadraticAssembly`,
  `testNumerics`, `testAssemblyEquivalence`, `testStudyUI`, `testImpedancePlots`.
- Nouveau `testMergeProbes` : export du circuit de sondes, rejet d'une sonde
  liée à une électrode, initialisation réelle de l'onglet dans une figure invisible.
- Export ANA de sondes vérifié numériquement et relu depuis le fichier produit.
- Inspection du code embarqué de `biocad.mlapp` : dépendances `assets`,
  `utils`, `src`, callbacks normaux `biocadStudyUI('init',...)` et `('run',...)` ;
  aucune dépendance à `src_version2` ou `biocad_version2`.
- Résolution MATLAB vérifiée : `biocad.mlapp`, `utils/biocadStudyUI.m`,
  `src/SolANA3D.m`.

Les journaux sont dans `simulation/merge_validation.log`,
`simulation/merge_probes_validation.log` et
`simulation/merge_integration_validation.log`.

Les simulations COMSOL complètes TiC et Case_3_2 n'ont pas été relancées après
cette fusion. Les résultats inférieurs à 1 % obtenus avant la fusion ne
constituent donc pas une nouvelle validation de bout en bout de cette version.
Le nouveau parcours natif d'export des sondes nécessite encore une exécution
avec un modèle COMSOL comportant les points sélectionnés.

Les avertissements MATLAB sur les variables globales décrivent l'architecture
existante ; ils ne sont pas des erreurs de syntaxe et n'ont pas été masqués.
Ouvrir `biocad.mlapp` pour utiliser la version intégrée ; l'application historique
`biocad_version2.mlapp` est conservée mais n'est pas le point d'entrée de production.
