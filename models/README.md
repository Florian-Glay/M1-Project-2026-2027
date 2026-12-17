# COMSOL models

All models are kept **flat in this folder**: the Validation tab, the tests and
the scripts refer to them by file name (`models/<name>.mph`).

Material labels are what BIOCAD reads (see the naming rules in the main
README). Probe points `pt3` / `pt4` enable the 4-point (probe) impedance.

## Reference cases (validation)

| File | Materials (COMSOL labels) | Probes | Purpose |
|---|---|---|---|
| `case_1_model.mph` | Culture_medium | – | Case 1: homogeneous medium, two electrodes (R ≈ 666 Ω) |
| `milieu_homogene_2_electrodes_coarse.mph` | Culture_medium | – | Case 1, coarse mesh (used by the Validation tab) |
| `milieu_homogene_2_electrodes_normal.mph` | Culture_medium | – | Case 1, normal mesh |
| `milieu_homogene_2_electrodes_extra_fin.mph` | Culture_medium | – | Case 1, extra-fine mesh (22 MB, not versioned) |
| `case_2_model.mph` | Culture_medium, Double_layer, Electrodes | – | Case 2: medium + electrical double layer (10 µm, Cdl = 0.1 F/m²) |
| `case_3_1_model.mph` | Culture_medium | pt3, pt4 | Case 3.1: 4-point measurement, homogeneous medium (≈ 333 Ω between probes) |
| `case_3_2_model.mph` | Culture_medium, Double_layer, Electrodes | pt3, pt4 | Case 3.2: 4-point measurement with double layer |
| `case_4_model.mph` | Culture medium, Matrix | – | Case 4: three slabs, medium / matrix / medium (763.6 Ω) |
| `milieu_heterogene_3_tranches_coarse.mph` | Culture medium, Matrix | – | Same file as `case_4_model.mph` (name used by the Validation tab) |
| `milieu_heterogene_3_tranches_normal.mph` | Culture medium, Matrix | – | Case 4, normal mesh |
| `milieu_heterogene_3_tranches_extra_fin.mph` | Culture medium, Matrix | – | Case 4, extra-fine mesh |

## Scientific geometries

| File | Materials | Purpose |
|---|---|---|
| `26_04_02_TiC_elec.mph` | Culture Medium, Matrix, Double Layer, Pt - Platinum, Glass (quartz), PDMS, Plastic | **TiC** microsystem with 4 Pt electrodes: target geometry of the PDAC study. Runs through BIOCAD's native TiC path (COMSOL study + SPICE + semi-analytical ANA). |
| `geometry_finale_mph.mph` | Culture_medium, Electrode | Earlier full geometry, without matrix |
| `geometry_finale_with_matrix_mph.mph` | Culture_medium, Electrode, Matrix | Earlier full geometry with matrix |

## Drafts

| File | Note |
|---|---|
| `Milieu homogène avec double couche électrique - Adel.mph` | Personal draft (labels `culture medium`, `Matrix`, `Electrods`) |
| `Milieu homogène, mesure à deux électrodes - Adel.mph` | Personal draft (label `Material 2` is not recognised by BIOCAD) |

`case_2_model_adel.mph` of earlier versions was byte-identical to
`case_2_model.mph` and is not kept.
