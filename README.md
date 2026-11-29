# Do Individual Publication Histories Support Phase-Based Career Models? A Diagnostic Framework

Replication code, analytical outputs, and computational reproducibility materials accompanying the manuscript submitted to *Scientometrics*.

## Authors

- Irene Gianeselli — Free University of Bozen-Bolzano, Italy ([ORCID](https://orcid.org/0000-0002-8689-3035))
- Alessandro Oronzo Caffò — University of Bari “Aldo Moro”, Italy ([ORCID](https://orcid.org/0000-0003-3973-8152))
- Andrea Bosco — University of Bari “Aldo Moro”, Italy ([ORCID](https://orcid.org/0000-0002-9458-3993))

**Corresponding author:** Irene Gianeselli — irene.gianeselli@unibz.it

## Author contributions (CRediT)

Irene Gianeselli: Conceptualization (lead), Methodology (lead), Software, Formal analysis, Investigation, Data curation, Visualization, Writing – original draft, Writing – review & editing.
Alessandro Oronzo Caffò: Methodology (supporting), Writing – review & editing.
Andrea Bosco: Conceptualization (supporting), Methodology (supporting), Supervision, Writing – review & editing.

Irene Gianeselli conceived and led the study, designed the methodological framework and simulation experiments, collected and curated the data, developed the analytical software, performed the statistical analyses, prepared the visualisations, and wrote and revised the manuscript. Alessandro Oronzo Caffò contributed to the methodological development and manuscript revision. Andrea Bosco contributed to the conceptual and methodological development, provided supervision, and participated in manuscript revision.

## Overview

This study introduces a diagnostic framework for assessing the inferential adequacy of phase-, regime-, and trajectory-based interpretations of individual publication histories. Its central premise is that analytical procedures can induce apparent regularities in publication histories, while genuine underlying structure may remain undetected.

The framework integrates lexical modelling, likelihood-ratio scoring informed by signal detection theory (SDT), percentile-based event definition, conditional Poisson intensity tests, Jensen–Shannon divergence (JSD), and latent-state Markov transition diagnostics.

Sensitivity analyses and four simulation experiments structured according to the ADEMP framework (Aims, Data-generating mechanisms, Estimands, Methods, and Performance measures) examine the operating characteristics of these procedures.

Educational psychometrics serves as an empirical case study. The retrieved corpus comprises 7,131 publications, 22,322 nominal author identifiers, and 27,345 author–document links. The observed publication histories are restricted to records meeting the retrieval criteria and do not represent complete academic careers.

The framework distinguishes three sources of inferential uncertainty:

- **Observational constraints:** publication density and temporal coverage.
- **Measurement-related constraints:** lexical representation, baseline specification, and event definition.
- **Statistical constraints:** attainable inferential resolution, reference-model specification, and uncertainty in latent-state estimation.

## Methodological contributions

The study addresses five methodological issues through mathematical formalisation, empirical analysis, and simulation:

- **Structural constraints on event definition:** mathematical derivation of the upper bound on event frequency under percentile-based selection.
- **Sensitivity of thematic classification:** empirical assessment of event agreement across alternative lexical specifications, baseline definitions, and document-length adjustments.
- **Limits of individual-level temporal inference:** combinatorial assessment of attainable statistical resolution under conditional randomisation.
- **Reference-model dependence of thematic persistence:** evaluation of Markov transition statistics under alternative permutation conditions and transition-counting specifications.
- **Propagation of latent-state uncertainty:** end-to-end simulations quantifying the loss of persistence detection capability associated with estimated thematic classifications.

## SPAMetrics R package

A dedicated R package, **SPAMetrics (version 0.1.0)**, was developed to facilitate reproducibility and further applications of the proposed diagnostic framework. The package implements the statistical procedures and graphical diagnostics described in the manuscript.

The replication script provided in this repository does not require SPAMetrics. It implements the manuscript-specific empirical analyses, sensitivity analyses, simulation experiments, and numerical and graphical exports using the dependencies listed below.

Package access, installation instructions, and citation details will be provided separately.

## Repository structure

```text
.
├── README.md
├── code_scientometrics.R
├── outoput_scientometrics_checkpoints.zip
└── outoput_scientometrics/
    ├── tables/          # Tables 1–6 (XLSX)
    ├── supplementary/   # Tables S1–S15 (XLSX)
    └── figures/         # Figures 1–4 (PDF and PNG)
```

The directory `outoput_scientometrics/` contains 29 analytical output files: six main tables, 15 supplementary tables, four PDF figures, and four PNG figures (600 dpi). File names follow the numbering of the manuscript. Tables with multiple panels are stored in separate worksheets within the corresponding workbook.

The archive `outoput_scientometrics_checkpoints.zip` contains 1,667 RDS files documenting intermediate computations, permutation reference distributions, replication-level simulation results, and computational configuration.

Thirteen additional checkpoints containing nominal author identifiers or Web of Science accession numbers are retained separately and excluded from public distribution.

## Data availability

The data analysed in this study were obtained from the Web of Science Core Collection and are subject to licensing restrictions. The original dataset is not included in this repository.

The replication script, derived analytical outputs, and shareable computational checkpoints are provided in the repository. The dataset, computational checkpoints excluded from public distribution, and additional reproducibility materials are available from the corresponding author upon reasonable request, subject to applicable licensing restrictions.

The bibliographic search was conducted on 17 January 2026. The full retrieval query, eligibility criteria, and preprocessing procedures are reported in Section 2.1 of the manuscript.

The replication script requires the original input workbook, `wos_merged_document_level.xlsx`, in the working directory. Required fields are `UT`, `AF`, `PY`, `AB_raw`, `TI_raw`, and `DE_raw`. The field `orcid.numbers` is required to reproduce the reported ORCID-based attribution diagnostics.

The MD5 checksum of the original input workbook is:

```text
61e4d293e4acf735fbb5e0f9acec38f7
```

Author identifiers are nominal. ORCID matches reflect the available bibliographic metadata and do not establish definitive author disambiguation.

## Software requirements

The analyses were conducted in R 4.6.1. The archived computational environment records the following package versions:

| Package | Version |
|---|---|
| readxl | 1.5.0.1 |
| dplyr | 1.2.1 |
| stringr | 1.6.0 |
| tidyr | 1.3.2 |
| quanteda | 4.5.1 |
| Matrix | 1.7-5 |
| mclust | 6.1.4 |
| irlba | 2.4.1 |
| readr | 2.2.0 |
| ggplot2 | 4.0.3 |
| scales | 1.4.0 |
| stopwords | 2.3 |
| SnowballC | 0.7.1 |
| writexl | 2.0.1 |

The script also uses `splines`, which is distributed with R. Complete session information is stored in `reproducibility.rds`.

Install the required packages, if necessary:

```r
install.packages(c(
  "readxl", "dplyr", "stringr", "tidyr", "quanteda",
  "Matrix", "mclust", "irlba", "readr", "ggplot2",
  "scales", "stopwords", "SnowballC", "writexl"
))
```

For numerical replication, use the archived software versions wherever possible. The installation command installs the package versions available for the user's R environment; it does not pin package versions.

## Reproducing the analyses

1. Download or clone the repository.
2. Obtain the original dataset through an authorised route and place it alongside `code_scientometrics.R`.
3. Open a fresh R session and set the working directory to the repository root.
4. Verify the input checksum and execute the script:

```r
stopifnot(
  unname(tools::md5sum("wos_merged_document_level.xlsx")) ==
    "61e4d293e4acf735fbb5e0f9acec38f7"
)

source("code_scientometrics.R", encoding = "UTF-8")
```

Alternatively, from the repository root:

```sh
Rscript --vanilla code_scientometrics.R
```

The script implements the full empirical analyses, sensitivity analyses, and four simulation experiments. Analytical parameters and random-number seeds are specified within the source code. The simulation experiments are computationally intensive.

Computational checkpoints support interrupted runs and are retained following successful completion.

For a complete independent execution, start with no existing checkpoint directory (`.outoput_scientometrics_checkpoints/`). All empirical analyses and simulations will be recomputed from the original input workbook.

The script writes the 29 numerical and graphical output files to `outoput_scientometrics/`, overwriting existing files with the same names. Use a separate working copy if the distributed outputs need to be preserved unchanged.

A successful execution ends with the following messages:

```text
Checkpoints retained: .outoput_scientometrics_checkpoints
Output: outoput_scientometrics
```

## Computational reproducibility

Analytical configurations, random-number seeds, software versions, input-file checksums, permutation reference distributions for the aggregate temporal and Markov diagnostics, and replication-level simulation outputs are retained for computational reproducibility.

### Checkpoint archive

Extract `outoput_scientometrics_checkpoints.zip` into the repository root:

```r
unzip("outoput_scientometrics_checkpoints.zip", exdir = ".")
```

The archive preserves the original checkpoint directory:

```text
.outoput_scientometrics_checkpoints/
├── signature.rds
├── reproducibility.rds
├── scores.rds
├── curve_*.rds
├── markov_null_*.rds
├── sim_lexical_*.rds
├── sim_markov_*.rds
└── sim_e2e_*.rds
```

The initial dot in the directory name is intentional and corresponds to the path defined in the replication script.

The publicly distributed checkpoints comprise:

| Checkpoint category | Files |
|---|---:|
| Lexical change simulations | 1,580 |
| Known-state Markov simulations | 60 |
| End-to-end latent-state simulations | 8 |
| Aggregate temporal diagnostics | 7 |
| Markov permutation reference distributions | 9 |
| Lexical scores | 1 |
| Computational signature | 1 |
| Reproducibility archive | 1 |
| **Total** | **1,667** |

The computational signature records the analytical configuration, input-file checksum, script checksum or identifier, R version, locale, and recorded package versions.

Checkpoint reuse requires a matching computational signature. Since the publicly distributed archive excludes 13 checkpoints containing bibliographic identifiers, a complete independent execution from the original dataset is recommended for numerical replication.

### Reproducibility archive

The file `reproducibility.rds` contains:

- Computational signature.
- R session information.
- Replication-level results of the aggregate temporal simulation.
- The corresponding null reference distribution.

The computational signature and reproducibility archive can be inspected directly in R without access to the original dataset:

```r
signature <- readRDS(
  ".outoput_scientometrics_checkpoints/signature.rds"
)

reproducibility <- readRDS(
  ".outoput_scientometrics_checkpoints/reproducibility.rds"
)

signature
reproducibility$session_info
```

The individual Poisson intensity and Jensen–Shannon divergence diagnostics retain test results without archiving their complete permutation reference distributions.

Checkpoints excluded from public distribution are retained by the corresponding author and are available upon reasonable request, subject to applicable licensing restrictions.

## Simulation experiments

The simulation study follows the ADEMP framework described by Morris et al. (2019) and comprises four complementary experiments.

| Experiment | Objective | Conditions | Replications |
|---|---|---:|---:|
| Lexical change detection | Recovery of isolated and sustained lexical changes across publication densities, perturbation strengths, and directions | 79 | 39,500 |
| Aggregate temporal organisation | Detection of departures from uniform event allocation | 3 | 1,500 |
| Markov persistence with known states | Transition estimation and persistence detection conditional on known state membership | 3 | 1,500 |
| End-to-end latent-state recovery | Evaluation of persistence detection when thematic states must be estimated from lexical observations | 2 | 200 |
| **Total** | | **87** | **42,700** |

All replication-level simulation outputs are retained in the publicly distributed checkpoint archive.

Simulation configurations, data-generating mechanisms, estimands, analytical methods, performance measures, random-number seeds, and replication counts are specified in the replication script and described in Section 2.6 of the manuscript. Summary results are reported in Tables 5–6 and Supplementary Tables S11–S14.

### Methodological reference

Morris, T. P., White, I. R., & Crowther, M. J. (2019). Using simulation studies to evaluate statistical methods. *Statistics in Medicine, 38*(11), 2074–2102. https://doi.org/10.1002/sim.8086

## Citation

If you use the replication code, analytical outputs, or diagnostic framework in your research, please cite:

Gianeselli, I., Caffò, A. O., & Bosco, A. (2026). *Do individual publication histories support phase-based career models? A diagnostic framework* [Manuscript submitted for publication].

Publication details and DOI will be added when available.

## Contact

For questions concerning the methodological framework, replication materials, data access, or the SPAMetrics R package, please contact:

**Irene Gianeselli**  
Free University of Bozen-Bolzano  
Cognitive and Educational Sciences Lab (CESLab)  
Faculty of Education  
Email: irene.gianeselli@unibz.it
