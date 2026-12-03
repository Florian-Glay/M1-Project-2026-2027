# BIOCAD

L'application principale est `biocad.mlapp` (MATLAB App Designer). Elle utilise les fonctions MATLAB de `src/` pour les calculs et de `utils/` pour l'interface et l'environnement. Les images sont dans `Assets/`. Les modèles COMSOL sont dans `models/`, les exemples de statistiques Imaris dans `celldemo_Statistics/` et les résultats dans `simulation/`.

## Démarrage

Ouvrir `biocad.mlapp` avec MATLAB et lancer l'application. Au démarrage, elle ajoute `Assets/`, `utils/` et `src/` au chemin MATLAB. La simulation complète nécessite COMSOL LiveLink, Xyce sous WSL et la configuration MPI décrite dans les guides d'installation.

## Code source de l'application

`biocad.m.txt` est une copie lisible du code MATLAB contenu dans `biocad.mlapp`. Après une modification dans App Designer, l'actualiser depuis l'archive ZIP : extraire le texte de `matlab/document.xml` (élément `w:t`) en UTF-8. Le fichier `.mlapp` reste la source exécutée par MATLAB.

Les fonctions 2D et les variantes `IniPara*.m` sont conservées dans `src/` pour les branches de calcul et les développements futurs. Les anciens fichiers de sauvegarde et les versions dupliquées ont été retirés. Les commentaires qui décrivent ces branches sont conservés.

Dans l'onglet des matériaux, le milieu de culture est dans un panneau rose et la matrice extracellulaire dans un panneau bleu, chacun avec ses champs de conductivité et de permittivité. Le panneau bleu apparaît quand le modèle COMSOL contient un matériau nommé `Matrix`, `Extracellular matrix` ou `Matrice extracellulaire`. Pour `26_04_02_TiC_elec.mph`, ces matériaux correspondent à `mat3` et `mat4` ; les valeurs saisies sont appliquées au modèle en mémoire avant l'étude. Les champs historiques CM1 et CM2 restent utilisés en interne pour ces deux matériaux.
