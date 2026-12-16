# Reading the Copom: Word Embeddings, Central Bank Text and Core Inflation Forecasts in Brazil

**Replication repository: data, code and supplementary material**

This repository contains the data, code and results needed to reproduce the empirical analysis of the article *Reading the Copom: Word Embeddings, Central Bank Text and Core Inflation Forecasts in Brazil*, by Jaqueline Mazuco and Bruno Tebaldi de Queiroz Barbosa (São Paulo School of Economics, FGV EESP).

> **Publication status:** working paper, not yet published in a journal. SSRN link: *to be added*.

---

## Table of Contents

- [Article Abstract](#article-abstract)
- [Authors](#authors)
- [Research Question and Method](#research-question-and-method)
- [Repository Structure](#repository-structure)
- [File Description](#file-description)
  - [`code/` — R scripts](#code--r-scripts)
  - [`data/` — Datasets](#data--datasets)
  - [`models/` — Word2Vec model](#models--word2vec-model)
  - [`results/` — Estimation outputs](#results--estimation-outputs)
  - [`paper/` — Article source](#paper--article-source)
- [Data](#data)
- [Prerequisites](#prerequisites)
- [How to Reproduce the Results](#how-to-reproduce-the-results)
- [Correspondence between the Article and the Repository](#correspondence-between-the-article-and-the-repository)
- [How to Cite](#how-to-cite)
- [License](#license)

---

## Article Abstract

Central bank communication has become a policy instrument in its own right, yet little is known about whether it helps forecast the core inflation in emerging economies. We ask whether the minutes of the Monetary Policy Committee (Copom) of the Central Bank of Brazil help forecast core inflation. We estimate word embeddings on the 233 minutes published between 2000 and 2025, extract textual factors by principal components, and add them to an autoregressive benchmark. Out-of-sample forecasts are evaluated at horizons of three, six and twelve months. We discover that the minutes carry information about future inflation, but it improves predictive performance only at the twelve-month horizon, where the mean squared forecast error falls by 5.2% relative to the benchmark. The minutes are therefore a useful input for forecasting core inflation about one year ahead.

**Keywords:** central bank communication; core inflation; inflation forecasting; natural language processing; word embeddings; Copom.
**JEL codes:** E31; E37; E58; C53.

---

## Authors

| Author | Affiliation | ORCID |
|---|---|---|
| Jaqueline Mazuco | São Paulo School of Economics (FGV EESP) | — |
| Bruno Tebaldi de Queiroz Barbosa | São Paulo School of Economics (FGV EESP) | [0000-0001-9638-5651](https://orcid.org/0000-0001-9638-5651) |

---

## Research Question and Method

**Question.** Do the minutes of the Copom help forecast Brazilian core inflation (IPCA-EX0) beyond the information already contained in past inflation?

**Method.**

1. **Corpus.** The 233 official English-language Copom minutes published between January 2000 and September 2025 are scraped from the Central Bank of Brazil website, converted from PDF to text, cleaned (removal of extraction artifacts and standalone numbers, lowercasing) and tokenized.
2. **Word embeddings.** A Word2Vec model (CBOW architecture, 100 dimensions) is trained on the corpus. Each set of minutes is represented by a 100-dimensional document vector.
3. **Textual factors.** Principal component analysis on the document vectors yields the textual factors (PC1–PC10). The monthly series is built by carrying the latest minutes forward to months without a meeting.
4. **Forecasting models.** Direct *h*-step regressions of accumulated core inflation (h = 3, 6, 12 months) on lags of monthly core inflation (AR benchmark) and, additionally, on the textual factors (ARX). Alternative models: ETS, ETSX and a naive forecast.
5. **Evaluation.** Recursive expanding-window forecasts from February 2010 onward (recursive PCA at each origin), compared by MSFE ratios, the Diebold–Mariano test (non-nested models) and the Clark–West test (AR vs. ARX, nested models).

---

## Repository Structure

```
mazuco-tebaldi-CopomEmbedding/
├── README.md                          # This file
├── LICENSE                            # MIT License
├── .gitignore
│
├── code/                              # R scripts that reproduce the paper's tables
│   ├── 01_in_sample_tables.R          # Tables 3, 4 and 8 (in-sample AR/ARX, NW-HAC)
│   └── 02_out_of_sample_clark_west.R  # Table 7 (recursive OOS, MSFE ratio, Clark–West)
│
├── data/
│   ├── raw/                           # Copom minutes as collected
│   │   ├── minutes_en_catalog.parquet
│   │   └── minutes_en_full.parquet
│   └── processed/                     # Cleaned corpus, embeddings, PCs, monthly panel
│       ├── minutes_en_full_clean.parquet
│       ├── minutes_tokens.parquet
│       ├── minutes_doc_embeddings.parquet / .xlsx
│       ├── minutes_pca_pc10.parquet / .xlsx
│       ├── minutes_pca_index.parquet / .xlsx
│       ├── pca_components_series.xlsx
│       └── monthly_text_ipca.parquet / .xlsx   # Main estimation dataset
│
├── models/                            # Trained Word2Vec (CBOW) model
│   ├── w2v_cbow.model
│   └── w2v_cbow_vectors.parquet
│
├── results/
│   ├── in_sample/                     # Coefficients, fit and PCA variance
│   ├── lag_selection/                 # Lag-length selection tests
│   ├── out_of_sample/                 # OOS forecasts, MSFE, DM and Clark–West tests
│   ├── tables_latex/                  # LaTeX tables (Portuguese, dissertation version)
│   ├── tables_png/                    # Rendered tables (Portuguese)
│   └── figures/                       # Descriptive figures (Portuguese)
│
└── paper/
    └── pt_original/                   # Initial Portuguese LaTeX version of the article
```

---

## File Description

### `code/` — R scripts

Both scripts are run **from the repository root** and write their outputs to `output/` (created automatically and ignored by git).

| File | Content |
|---|---|
| `01_in_sample_tables.R` | Full-sample OLS estimation of the AR and ARX models for h = 3, 6, 12, with Newey–West HAC standard errors (Bartlett kernel, bandwidth h − 1). Runs the ARX with 10 PCs (Tables 3 and 4) and with 4 PCs (Table 8, robustness). AIC/BIC count only the regression coefficients. |
| `02_out_of_sample_clark_west.R` | Recursive expanding-window forecasts (first origin February 2010), recursive PCA on the 100-dimensional document embeddings at each origin, MSFE ratio ARX/AR and the one-sided Clark–West (2007) test with Newey–West long-run variance, for 1, 4 and 10 PCs (Table 7). The option `realized_only = TRUE` gives a strict real-time variant in which the estimation sample only uses targets fully observed at the forecast origin; the default (`FALSE`) reproduces the paper. |

### `data/` — Datasets

**`data/raw/`**

| File | Content |
|---|---|
| `minutes_en_full.parquet` | 233 Copom minutes (Jan 2000 – Sep 2025): release date (`data_publicacao`), source page URL (`fonte_page`), PDF URL (`pdf_url`) and the extracted English text (`texto_en`). |
| `minutes_en_catalog.parquet` | Control record from the scraping routine (date, source catalog URL and content hash). |

**`data/processed/`**

| File | Content |
|---|---|
| `minutes_en_full_clean.parquet` | Same as the raw corpus plus the cleaned text (`texto_clean`). |
| `minutes_tokens.parquet` | Cleaned text and the token list (`tokens`) of each set of minutes, the input to Word2Vec. |
| `minutes_doc_embeddings.parquet` / `.xlsx` | 100-dimensional document vector of each set of minutes (`doc_emb_0` … `doc_emb_99`). |
| `minutes_pca_pc10.parquet` / `.xlsx` | First ten principal components of the document vectors, per set of minutes (full sample). |
| `pca_components_series.xlsx` | First five principal components per set of minutes. |
| `minutes_pca_index.parquet` / `.xlsx` | First principal component (`pca1`) and its standardized version (`pca1_std`) per set of minutes. |
| **`monthly_text_ipca.parquet` / `.xlsx`** | **Main estimation dataset**: 314 monthly observations (Feb 2000 – Mar 2026). Columns: `data` (month); `IPCA_dessaz` (**core inflation IPCA-EX0, % m/m, BCB SGS 11427** — despite the name, the series is *not* seasonally adjusted; it is the dependent-variable source used in the paper); `IPCA_mm` and `IPCA_12m` (headline IPCA, not used in the paper's models); `PC1_std` … `PC10_std` (standardized full-sample PCs); `doc_emb_0` … `doc_emb_99` (document embeddings). Textual variables are carried forward from the latest minutes to months without a meeting. |

### `models/` — Word2Vec model

| File | Content |
|---|---|
| `w2v_cbow.model` | Trained Word2Vec model (CBOW, 100 dimensions), saved in the Python `gensim` format. |
| `w2v_cbow_vectors.parquet` | Word vectors of the model's 8,582-word vocabulary (one row per word, 100 columns). |

### `results/` — Estimation outputs

These are the outputs produced by the authors' original pipeline. Sheet and column names are partly in Portuguese.

**`results/in_sample/`**

| File | Content |
|---|---|
| `pca_explained_variance.xlsx` | Explained and cumulative variance of the 100 principal components (Table 2). |
| `coeficientes_ar_arx.xlsx` | AR and ARX (4 PCs) coefficients by horizon and summary fit statistics. |
| `ar_text_results.xlsx` | AR vs. AR + text comparison, coefficients and F-tests of the textual block by horizon. |

**`results/lag_selection/`** — Tests used to select the lag structure (Section 4 of the paper): sequential, individual and likelihood-ratio tests of the lags of core inflation and of the textual factors, for each horizon (`lag_selection*.xlsx`, `lag_lr_tests.xlsx`; `lag_selection_lr.ods` is an OpenDocument copy).

**`results/out_of_sample/`**

| File | Content |
|---|---|
| `oos_msfe_results.xlsx` | AR vs. ARX out-of-sample RMSE, MSFE ratio and DM p-value for 1, 4 and 10 PCs; sheet `Forecasts_Detail` holds every forecast. |
| `oos_forecasts_detail.parquet` | Same forecast-by-forecast detail (`y_true`, AR and ARX forecasts and errors). |
| `clark_west_results.xlsx` | Clark–West statistics and p-values (Table 7). |
| `oos_all_models.xlsx` | RMSE, MSFE ratios and DM tests for AR, ARX (PC10), ETS, ETSX (PC10) and Naive (Tables 5 and 6). |
| `forecast_h3.xlsx`, `forecast_h6.xlsx`, `forecast_h12.xlsx`, `forecast_summary.xlsx` | Outputs of an earlier, exploratory forecasting exercise; not reported in the article. |

**`results/tables_latex/`, `results/tables_png/`, `results/figures/`** — LaTeX and rendered versions of the tables and descriptive figures from the Portuguese (dissertation) version of the study. Numbers may differ from the final article where specifications were later revised (e.g., the article's Tables 3–4 use 10 PCs, while some dissertation tables use 4 PCs).

### `paper/` — Article source

`paper/pt_original/` contains the initial Portuguese LaTeX version of the article (`main.tex` and section files, `bibliografia.bib`).

---

## Data

- **Text:** 233 English-language minutes of the Copom, Central Bank of Brazil, January 2000 – September 2025 ([bcb.gov.br](https://www.bcb.gov.br/en/publications/copomminutes)).
- **Inflation:** monthly core inflation IPCA-EX0 (IPCA excluding food at home and administered prices), Central Bank of Brazil, SGS series 11427; underlying price index computed by IBGE.
- **Monthly panel:** February 2000 – March 2026 (314 observations). The inflation series extends six months beyond the last minutes so that the last forecast origins can be evaluated.
- **Out-of-sample period:** forecast origins from February 2010; 191, 188 and 182 forecasts at h = 3, 6 and 12.

The underlying public data remain subject to the terms of use of their original sources (BCB, IBGE).

---

## Prerequisites

| Software | Use | Notes |
|---|---|---|
| R ≥ 4.1 | Scripts in `code/` | Packages: `readxl`, `sandwich` (`install.packages(c("readxl", "sandwich"))`); everything else is base R. |
| Python ≥ 3.9 (optional) | Reading the `.parquet` files and the Word2Vec model | `pandas`, `pyarrow`, `gensim`. The `.xlsx` copies of the main datasets can be used instead of `.parquet`. |
| Excel or LibreOffice (optional) | Browsing the result workbooks | — |

---

## How to Reproduce the Results

```bash
git clone https://github.com/btebaldi/mazuco-tebaldi-CopomEmbedding.git
cd mazuco-tebaldi-CopomEmbedding

# 1. In-sample estimation: Tables 3, 4 (10 PCs) and 8 (4 PCs)
Rscript code/01_in_sample_tables.R

# 2. Out-of-sample evaluation: Table 7 (Clark–West, AR vs. ARX)
Rscript code/02_out_of_sample_clark_west.R
```

Both scripts read `data/processed/monthly_text_ipca.xlsx` and save CSV files in `output/`. The second script re-estimates the PCA and the regressions at each of ~190 origins for 3 horizons and 3 PC sets; it runs in under a minute on a standard laptop. Both scripts were tested with R 4.x and reproduce the values reported in the article.

**Upstream steps (pre-computed).** The collection of the minutes, text cleaning, Word2Vec training, PCA and construction of the monthly panel were carried out in Python. Their outputs are provided at each stage in `data/` and `models/`, so the tables can be reproduced from `monthly_text_ipca` without re-running that pipeline.

---

## Correspondence between the Article and the Repository

| Article element | Where to find it |
|---|---|
| Table 1 – Descriptive statistics | `data/processed/monthly_text_ipca.xlsx`; `results/tables_latex/tabela_01_descritivas.tex` |
| Table 2 – Variance explained by the principal components | `results/in_sample/pca_explained_variance.xlsx` |
| Table 3 – Estimated coefficients, AR and ARX (10 PCs) | `code/01_in_sample_tables.R` → `output/table3_coefficients_pc10.csv` |
| Table 4 – In-sample goodness of fit | `code/01_in_sample_tables.R` → `output/table4_goodness_of_fit_pc10.csv` |
| Table 5 – Root mean squared forecast error | `results/out_of_sample/oos_all_models.xlsx` |
| Table 6 – MSFE ratio and Diebold–Mariano test | `results/out_of_sample/oos_all_models.xlsx` |
| Table 7 – Clark–West test, AR vs. ARX | `code/02_out_of_sample_clark_west.R` → `output/table7_clark_west.csv`; `results/out_of_sample/clark_west_results.xlsx` |
| Table 8 – Coefficients with four PCs (robustness) | `code/01_in_sample_tables.R` → `output/table3_coefficients_pc4.csv`; `results/in_sample/coeficientes_ar_arx.xlsx` |
| Table 9 – Holdout evaluation (Oct 2025 – Nov 2026) | Not yet included in this repository |
| Lag-length selection (Section 4) | `results/lag_selection/` |
| Word embeddings | `models/`; `data/processed/minutes_doc_embeddings.*` |

---

## How to Cite

If you use data, code or other material from this repository, please cite it as:

```bibtex
@misc{barbosa2026repositoryCopom,
  author       = {Barbosa, Bruno Tebaldi de Queiroz},
  title        = {repository of Reading the Copom: Word Embeddings, Central Bank Text and Core Inflation Forecasts in Brazil},
  year         = {2026},
  publisher    = {GitHub},
  howpublished = {\url{https://github.com/btebaldi/mazuco-tebaldi-CopomEmbedding}},
  url          = {https://github.com/btebaldi/mazuco-tebaldi-CopomEmbedding},
  note         = {Data repository. Access in: [date]}
}
```

---

## License

The code in this repository is licensed under the [MIT License](LICENSE). Third-party data (Central Bank of Brazil, IBGE) remain subject to the terms of use of their original sources.
