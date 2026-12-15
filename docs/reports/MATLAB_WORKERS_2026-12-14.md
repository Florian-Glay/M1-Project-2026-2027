# Workers MATLAB : correction et mesure TiC

Le précédent essai demandait 12 workers mais n'en utilisait qu'un : le budget
était calculé sur la moitié de la mémoire encore libre. Il n'avait donc pas
validé une accélération parallèle réelle.

## Fonctionnement corrigé

- Deux sélecteurs indépendants dans Study : processus Xyce et workers MATLAB.
- Workers MATLAB : 50 % de la RAM totale nominale, avec 4 Gio réservés par
  worker, dans la limite des cœurs CPU. Pour 32 Gio : 4 workers maximum.
- La RAM visible par Windows est arrondie au Gio supérieur pour tenir compte
  de la réservation matérielle. Les 4 Gio sont un budget de planification,
  pas une limite mémoire imposée par Windows à chaque processus.
- Les fréquences sont réparties entre processus MATLAB locaux, chacun avec
  un thread de calcul. Le pool local inactif est redimensionné si nécessaire.
- Un échec du parallèle déclenche un recalcul séquentiel complet avec une
  raison explicite. Les résultats partiels ne sont pas conservés.
- Les processus Xyce sélectionnés restent utilisés pour les circuits réduits
  comme pour les circuits complets.

## Mesure réelle du 14 décembre 2026

Réseau TiC sauvegardé : maillage de 5 638 sommets / 31 308 tétraèdres,
42 539 inconnues électriques après liaison des électrodes, 73 fréquences.
Les mêmes matrices et fréquences sont utilisées pour les deux exécutions.

| Résolution du réseau + réduction RC | Temps |
|---|---:|
| Séquentiel | 379,523 s |
| 4 workers demandés et effectivement utilisés | 193,086 s |

Accélération mesurée : **1,966×**, soit **49,1 % de temps en moins**.
Le temps parallèle inclut la création et la fermeture du pool ainsi que la
réduction RC. Il ne s'agit pas du temps complet d'une étude FEM + SPICE + ANA ;
COMSOL FEM n'a pas été relancé pour ce benchmark.

Écart relatif maximal d'impédance : **9,04 × 10⁻¹¹**.
Écart relatif des champs (norme de Frobenius) : **1,88 × 10⁻¹¹**.
L'exactitude n'a donc pas été échangée contre la vitesse.

## Vérification et reproduction

Tests : `testStudyUI`, `testReducedNetwork`, `testRCFrequencyParallel` et
analyse syntaxique de tous les fichiers de production `src/` et `utils/`.
Les plafonds 16/32/64 Gio, l'indépendance des sélecteurs, le repli sans budget
parallèle et la création du nouveau contrôle dans une interface existante
sont couverts.

```matlab
addpath('src','utils','tests','tests/validation');
testStudyUI;
testReducedNetwork;
testRCFrequencyParallel;
benchmarkSavedRCWorkers;
```

Journaux : `simulation/workers_4_validation.log`,
`simulation/workers_ui_final.log`.
Mesures : `simulation/validation/TiC_P2_level7_9ppd/workers_comparison.mat`.
Les temps dépendent de la charge de la machine ; le gain ci-dessus correspond
à l'exécution mesurée, pas à une garantie pour tous les maillages.
