# Do Individual Publication Histories Support Phase-Based Career Models? A Diagnostic Framework

Replication code, analytical outputs, and computational reproducibility materials accompanying the manuscript submitted to *Scientometrics*.

## Authors

- Irene Gianeselli — Free University of Bozen-Bolzano, Italy ([ORCID](https://orcid.org/0000-0002-8689-3035))
- Alessandro Oronzo Caffò — University of Bari “Aldo Moro”, Italy ([ORCID](https://orcid.org/0000-0003-3973-8152))
- Andrea Bosco — University of Bari “Aldo Moro”, Italy ([ORCID](https://orcid.org/0000-0002-9458-3993))

**Corresponding author:** Irene Gianeselli — irene.gianeselli@unibz.it

## Overview

This study introduces a diagnostic framework for assessing the inferential adequacy of phase-, regime-, and trajectory-based interpretations of individual publication histories. The framework integrates lexical modelling, likelihood-ratio scoring informed by signal detection theory, percentile-based event definition, conditional Poisson intensity tests, Jensen–Shannon divergence, and latent-state Markov transition diagnostics. Sensitivity analyses and four simulation experiments under known data-generating mechanisms examine the operating characteristics of these procedures.

Educational psychometrics serves as an empirical case study. The retrieved corpus comprises 7,131 publications, 22,322 nominal author identifiers, and 27,345 author–document links. The observed publication histories are restricted to records meeting the retrieval criteria and do not represent complete academic careers.

The framework distinguishes three sources of inferential uncertainty:

- **Observational constraints:** publication density and temporal coverage.
- **Measurement-related constraints:** lexical representation, baseline specification, and event definition.
- **Statistical constraints:** attainable inferential resolution, reference-model specification, and uncertainty in latent-state estimation.

## SPAMetrics R package

A dedicated R package, **SPAMetrics (version 0.1.0)**, was developed to facilitate reproducibility and further applications of the proposed diagnostic framework. The package incorporates the statistical procedures and graphical diagnostics described in the manuscript.

The replication script provided in this repository does not require the installation of SPAMetrics. It implements the manuscript-specific empirical analyses, sensitivity analyses, simulation experiments, and numerical and graphical exports using the dependencies listed below.

Package access, installation instructions, and citation details will be provided once available.

## Repository structure

```text
.
├── README.md
├── code_scientometrics.R
├── .outoput_scientometrics_checkpoints/
│   ├── signature.rds
│   ├── reproducibility.rds
│   └── ...             # Computational checkpoints (RDS)
└── outoput_scientometrics/
    ├── tables/         # Tables 1–6 (XLSX)
    ├── supplementary/  # Tables S1–S15 (XLSX)
    └── figures/        # Figures 1–4 (PDF and PNG)
```

The directory `outoput_scientometrics/` contains 29 analytical output files: six main tables, 15 supplementary tables, four PDF figures, and four PNG figures (600 dpi). File names follow the numbering of the manuscript. Tables with multiple panels are stored in separate worksheets within the corresponding workbook.

The directory `.outoput_scientometrics_checkpoints/` contains the computational checkpoints and the reproducibility archive generated during the analytical workflow. These materials complement the numerical and graphical outputs by documenting intermediate computations, permutation reference distributions, and simulation results.

## Data availability

The data analysed in this study were obtained from the Web of Science Core Collection and are subject to licensing restrictions. The original dataset is not included in this repository.

The replication script, derived analytical outputs, computational checkpoints, and reproducibility archive are included in the repository. The original dataset and any additional materials not distributed here are available from the corresponding author upon reasonable request, subject to applicable licensing restrictions.

The bibliographic search was conducted on 17 January 2026. The full retrieval query, eligibility criteria, and preprocessing procedures are reported in Section 2.1 of the manuscript.

The replication script requires the original input workbook, `wos_merged_document_level.xlsx`, in the working directory. Required fields are `UT`, `AF`, `PY`, `AB_raw`, `TI_raw`, and `DE_raw`. The field `orcid.numbers`, when present, is used for the author-attribution audit and is required to reproduce the reported ORCID-based diagnostics.

The MD5 checksum of the original input workbook is:

```text
61e4d293e4acf735fbb5e0f9acec38f7
```

Author identifiers are nominal. ORCID matches reflect the available bibliographic metadata and do not establish definitive author disambiguation.

## Software requirements

The analyses were conducted in R 4.6.1. The software versions recorded for the original analytical execution are reported below.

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

The script also requires `writexl` for Excel export and `splines`, which is distributed with R. Complete session information for the archived execution, including the version of `writexl`, is stored in `reproducibility.rds`.

Install the required packages, if necessary:

```r
install.packages(c(
  "readxl", "dplyr", "stringr", "tidyr", "quanteda",
  "Matrix", "mclust", "irlba", "readr", "ggplot2",
  "scales", "stopwords", "SnowballC", "writexl"
))
```

For numerical replication, use the archived software versions wherever possible. The installation command above installs the versions available for the user's R environment; it does not pin package versions.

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

Computational checkpoints support interrupted runs and are retained following successful completion. The repository includes the checkpoints generated during the archived analytical execution.

Checkpoint reuse requires a matching computational signature, including the input-file checksum, analytical configuration, script checksum or identifier, R version, locale, and recorded package versions.

For a complete independent execution without reusing archived computations, rename or remove the existing checkpoint directory (`.outoput_scientometrics_checkpoints/`) before running the script.

The script writes the 29 numerical and graphical output files to `outoput_scientometrics/`, overwriting existing files with the same names. Use a separate working copy if the distributed outputs and computational checkpoints need to be preserved unchanged.

A successful execution ends with the following messages:

```text
Checkpoints retained: .outoput_scientometrics_checkpoints
Output: outoput_scientometrics
```

## Computational reproducibility

Analytical configurations, random-number seeds, software versions, input-file checksums, permutation reference distributions for the aggregate temporal and Markov diagnostics, and replication-level simulation outputs are retained for computational reproducibility.

The directory `.outoput_scientometrics_checkpoints/` includes the following materials:

- Computational signature and analytical configuration.
- Input-file and script identification information.
- Intermediate lexical scores and analytical results.
- Conditional Poisson intensity test results.
- Jensen–Shannon divergence diagnostic results.
- Sensitivity analysis results.
- Latent-state estimation and Markov transition diagnostics.
- Permutation reference distributions for the aggregate temporal and Markov diagnostics.
- Replication-level outputs from the four simulation experiments.
- R session information.

The file `signature.rds` records the computational signature used to verify checkpoint compatibility.

The additional archive `reproducibility.rds` contains the computational signature, R session information, replication-level results of the aggregate temporal simulation, and its null reference distribution.

The individual Poisson intensity and Jensen–Shannon divergence diagnostics retain test results without archiving their complete permutation reference distributions.

The computational signature and reproducibility archive can be inspected directly in R:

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

The computational checkpoints and reproducibility archive are distributed alongside the replication script and the numerical and graphical outputs to support independent examination of the analytical workflow.

## Simulation experiments

The replication materials include four complementary simulation experiments designed to evaluate the operating characteristics of the diagnostic framework under known data-generating mechanisms.

1. **Lexical change detection:** recovery of isolated and sustained lexical changes under varying publication densities, perturbation strengths, and directions relative to the field-level lexical profile.
2. **Aggregate temporal organisation:** detection of departures from uniform event allocation under empirical publication-year configurations.
3. **Markov persistence with known states:** estimation of transition probabilities and detection of persistence conditional on known state membership.
4. **End-to-end latent-state recovery:** evaluation of persistence detection when thematic states must be estimated from lexical observations.

Simulation configurations, generating mechanisms, random-number seeds, performance measures, and replication counts are specified in the replication script. Replication-level results are retained in the computational checkpoints, while summary results are reported in the main and supplementary tables.

## Citation

If you use the replication code, analytical outputs, or diagnostic framework in your research, please cite:

Gianeselli, I., Caffò, A. O., & Bosco, A. (2026). *Do individual publication histories support phase-based career models? A diagnostic framework* [Manuscript submitted for publication].

The publication details and DOI will be added when available.

## Contact

For questions concerning the methodological framework, replication materials, data access, or the SPAMetrics R package, please contact:

Irene Gianeselli  
Free University of Bozen-Bolzano  
Cognitive and Educational Sciences Lab (CESLab)  
Faculty of Education  
Email: irene.gianeselli@unibz.it
