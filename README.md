# Do Individual Publication Histories Support Phase-Based Career Models? A Diagnostic Framework

Replication code and analytical outputs accompanying the manuscript submitted to *Scientometrics*.

## Authors

- Irene Gianeselli — Free University of Bozen-Bolzano, Italy ([ORCID](https://orcid.org/0000-0002-8689-3035))
- Alessandro Oronzo Caffò — University of Bari “Aldo Moro”, Italy ([ORCID](https://orcid.org/0000-0003-3973-8152))
- Andrea Bosco — University of Bari “Aldo Moro”, Italy ([ORCID](https://orcid.org/0000-0002-9458-3993))

**Corresponding author:** Irene Gianeselli — irene.gianeselli@unibz.it

## Overview

This study introduces a diagnostic framework for assessing the empirical adequacy of phase-, regime-, and trajectory-based interpretations of individual publication histories. The framework integrates lexical modelling, likelihood-ratio scoring informed by signal detection theory, percentile-based event definition, conditional Poisson intensity tests, Jensen–Shannon divergence, and latent-state Markov transition diagnostics. Sensitivity analyses and simulations under known generating mechanisms examine the operating characteristics of these procedures.

Educational psychometrics serves as an empirical case study. The retrieved corpus comprises 7,131 publications, 22,322 nominal author identifiers, and 27,345 author–document links. The observed publication histories are restricted to the retrieval criteria and do not represent complete academic careers.

## Repository structure

```text
.
├── README.md
├── code_scientometrics.R
└── outoput_scientometrics/
    ├── tables/          # Tables 1–6 (XLSX)
    ├── supplementary/   # Tables S1–S15 (XLSX)
    └── figures/         # Figures 1–4 (PDF and PNG)
```

The directory `outoput_scientometrics/` contains 29 files: six main tables, 15 supplementary tables, four PDF figures, and four PNG figures (600 dpi). File names follow the numbering of the manuscript. Tables with multiple panels are stored in separate worksheets within the corresponding workbook.

## Data availability

The data analysed in this study were obtained from the Web of Science Core Collection and are subject to licensing restrictions. The original dataset is not included in this repository. The dataset and additional reproducibility materials are available from the corresponding author upon reasonable request, subject to applicable licensing restrictions.

The bibliographic search was conducted on 17 January 2026. The full retrieval query, eligibility criteria, and preprocessing procedures are reported in Section 2.1 of the manuscript.

The replication script requires the original input workbook, `wos_merged_document_level.xlsx`, in the working directory. Required fields are `UT`, `AF`, `PY`, `AB_raw`, `TI_raw`, and `DE_raw`. The field `orcid.numbers`, when present, is used for the author-attribution audit and is required to reproduce the reported ORCID-based diagnostics.

The MD5 checksum of the original input workbook is:

```text
61e4d293e4acf735fbb5e0f9acec38f7
```

Author identifiers are nominal identities. ORCID matches reflect the available bibliographic metadata and do not establish definitive author disambiguation.

## Software requirements

The analyses were conducted in R 4.6.1. The archived R session records the following versions of the principal packages:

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

The script also requires `writexl` for Excel export and the base R package `splines`. The version of `writexl` is not recorded in the archived session information.

Install the required packages, if necessary:

```r
install.packages(c(
  "readxl", "dplyr", "stringr", "tidyr", "quanteda",
  "Matrix", "mclust", "irlba", "readr", "ggplot2",
  "scales", "stopwords", "SnowballC", "writexl"
))
```

For numerical replication, use the original software versions wherever possible. The installation command above installs the versions available for the user's R environment; it does not pin package versions.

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

The script includes the full empirical analyses, sensitivity analyses, and simulation experiments. Analytical parameters and random-number seeds are specified within the source code. The simulation experiments are computationally intensive. Temporary checkpoints support interrupted runs and are removed following successful completion. For a complete run without reusing previous computations, start with no existing checkpoint directory (`.outoput_scientometrics_checkpoints`).

The script writes the 29 analytical output files to `outoput_scientometrics/`, overwriting existing files with the same names. Use a separate working copy if the distributed outputs need to be preserved unchanged. A successful run ends with the message `Output: outoput_scientometrics`.

## Citation

Gianeselli, I., Caffò, A. O., & Bosco, A. (2026). *Do individual publication histories support phase-based career models? A diagnostic framework* [Manuscript submitted for publication].

The publication details and DOI will be added when available.
