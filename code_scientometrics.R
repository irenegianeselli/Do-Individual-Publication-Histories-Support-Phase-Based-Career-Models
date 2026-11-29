# ==============================================================================
# Do Individual Publication Histories Support Phase-Based Career Models?
# A Diagnostic Framework
#
# Authors
# Irene Gianeselli* (ORCID: 0000-0002-8689-3035) [1]
# Alessandro Oronzo Caffò (ORCID: 0000-0003-3973-8152) [2]
# Andrea Bosco (ORCID: 0000-0002-9458-3993) [2]
#
# Affiliations
# [1] Free University of Bozen-Bolzano,
#     Cognitive and Educational Sciences Lab (CESLab), Faculty of Education,
#     Viale Ratisbona 16, I-39042 Brixen-Bressanone (BZ), Italy.
#
# [2] University of Bari “Aldo Moro”,
#     Department of Education, Psychology, Communication Sciences,
#     Palazzo Chiaia - Napolitano, Via Scipione Crisanzio 42,
#     70122 Bari (BA), Italy.
#
# * Corresponding author: irene.gianeselli@unibz.it
# Contributing authors: alessandro.caffo@uniba.it; andrea.bosco@uniba.it
# ==============================================================================

# 00. Setup and configuration

suppressPackageStartupMessages({
  library(readxl)
  library(dplyr)
  library(stringr)
  library(tidyr)
  library(quanteda)
  library(Matrix)
  library(splines)
  library(mclust)
  library(irlba)
  library(readr)
  library(ggplot2)
})

set.seed(123)

INPUT <- "wos_merged_document_level.xlsx"
RUN_SIMULATION <- TRUE
SCRIPT_ID <- "2026-11-27-v1"
RESUME <- TRUE

OUT <- "outoput_scientometrics"
CACHE <- paste0(".", OUT, "_checkpoints")

EVENT_QUANTILE <- .95
MIN_DOCFREQ <- 5L
LAPLACE_ALPHA <- 1
POISSON_NS_DF <- 3L
SVD_DIM <- 10L
GMM_G_RANGE <- 2:10

MIN_POSTEVENT_DOC <- 50L
MARKOV_MIN_SEQ <- 2L
MARKOV_MIN_AUTH <- 10L
INCLUDE_EVENT_PAPER <- TRUE

FAVORABLE_KS <- c(5L, 10L)
LOO_SAMPLE_N <- 2000L

TEST_ALPHA <- .05
MIN_SEGMENT <- 2L
EXACT_LIMIT <- 5000L

TIMING_REPS <- 1999L
MARKOV_REPS <- 1999L
CURVE_REPS <- 1999L
SHIFT_REPS <- 999L

SIM_REPS <- 500L
SIM_PERM <- 199L
SIM_N <- c(1L, 2L, 3L, 5L, 10L, 20L, 38L)
SIM_STRENGTH <- c(.25, .50, .75)
GMM_EXT_RANGE <- 1:15
RIDGE_LAMBDA <- 1e-4
SIM_MARKOV_REPS <- 500L
SIM_E2E_REPS <- 100L
SIM_E2E_AUTHORS <- 150L
SIM_BATCH <- 25L
SENS_MARKOV_REPS <- 1999L

if (!requireNamespace("writexl", quietly = TRUE))
  stop("Install the export package: install.packages('writexl')")
stopifnot(RUN_SIMULATION)
dir.create(CACHE, recursive = TRUE, showWarnings = FALSE)

stage <- function(x) message(x)
reports <- new.env(parent = emptyenv())
record <- function(x, name) {
  assign(name, as_tibble(x), envir = reports)
  invisible(NULL)
}
report <- function(name) get(name, envir = reports, inherits = FALSE)

# Checkpoints are keyed by input, configuration and package versions.
if (!file.exists(INPUT)) stop("Input not found: ", INPUT, " | ", getwd())
config_names <- c("SCRIPT_ID", "EVENT_QUANTILE", "MIN_DOCFREQ", "LAPLACE_ALPHA",
                  "POISSON_NS_DF", "SVD_DIM", "GMM_G_RANGE", "GMM_EXT_RANGE", "MIN_POSTEVENT_DOC",
                  "MARKOV_MIN_SEQ", "MARKOV_MIN_AUTH", "INCLUDE_EVENT_PAPER", "FAVORABLE_KS",
                  "LOO_SAMPLE_N", "TEST_ALPHA", "MIN_SEGMENT", "EXACT_LIMIT", "TIMING_REPS",
                  "MARKOV_REPS", "CURVE_REPS", "SHIFT_REPS", "RUN_SIMULATION", "SIM_REPS",
                  "SIM_PERM", "SIM_N", "SIM_STRENGTH", "RIDGE_LAMBDA", "SIM_MARKOV_REPS",
                  "SIM_BATCH", "SENS_MARKOV_REPS", "SIM_E2E_REPS", "SIM_E2E_AUTHORS")
source_path <- tryCatch(sys.frame(1)$ofile, error = function(e) NULL)
if (is.null(source_path)) {
  a <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(a)) source_path <- sub("^--file=", "", a[1])
}
if (is.null(source_path) && file.exists("Scientometrics.R"))
  source_path <- "Scientometrics.R"
signature <- list(config = mget(config_names), input = unname(tools::md5sum(INPUT)),
                  script = if (!is.null(source_path) && file.exists(source_path))
                    unname(tools::md5sum(source_path)) else SCRIPT_ID,
                  R = R.version.string, locale = Sys.getlocale(),
                  packages = sapply(c("quanteda","stopwords","SnowballC","Matrix","mclust","irlba",
                                      "dplyr","tidyr","stringr","readxl","readr","ggplot2"),
                                    function(p) as.character(utils::packageVersion(p))))
sig_path <- file.path(CACHE, "signature.rds")
if (file.exists(sig_path) && !identical(readRDS(sig_path), signature))
  stop("Input, script, software or settings changed. Remove or rename the temporary checkpoint directory: ", CACHE)
if (!file.exists(sig_path)) saveRDS(signature, sig_path)
cached <- function(key, fun) {
  path <- file.path(CACHE, paste0(key, ".rds"))
  if (RESUME && file.exists(path)) {
    stage(paste("Checkpoint loaded |", key)); return(readRDS(path))
  }
  ans <- fun()
  tmp <- tempfile(tmpdir = dirname(path)); saveRDS(ans, tmp)
  if (file.exists(path)) unlink(path)
  if (!file.rename(tmp, path)) stop("Cannot write checkpoint: ", key)
  ans
}

safe_mean <- function(x) {
  if (any(is.finite(x))) mean(x[is.finite(x)]) else NA_real_
}

safe_cor <- function(x, y) {
  ok <- is.finite(x) & is.finite(y)
  if (n_distinct(x[ok]) < 2L || n_distinct(y[ok]) < 2L) return(NA_real_)
  cor(x[ok], y[ok], method = "spearman")
}

mc_p <- function(obs, null) {
  if (!is.finite(obs) || !length(null) || any(!is.finite(null))) return(NA_real_)
  (1 + sum(null >= obs - 1e-8)) / (length(null) + 1)
}

flag_events <- function(x, p = EVENT_QUANTILE) {
  stopifnot(length(x) > 0L, all(is.finite(x)))
  as.integer(x > quantile(x, p, type = 7, names = FALSE))
}

max_events <- function(n, p = EVENT_QUANTILE) {
  as.integer(ceiling((n - 1) * (1 - p) - 1e-10))
}

stopifnot(identical(max_events(c(1, 2, 21, 22)), c(0L, 1L, 1L, 2L)))

theme_apa <- theme_classic(base_size = 12) +
  theme(axis.text = element_text(colour = "black"),
        axis.title = element_text(face = "bold"),
        plot.title = element_text(face = "bold"),
        plot.caption = element_text(hjust = 0, size = 9))

# 01. Corpus construction

stage("01 | Corpus preparation")

raw <- read_excel(INPUT)
required <- c("UT", "AF", "PY", "AB_raw", "TI_raw", "DE_raw")

if (length(setdiff(required, names(raw))))
  stop("Missing fields: ", paste(setdiff(required, names(raw)), collapse = ", "))

papers <- raw %>%
  transmute(paper_id = as.character(UT),
            year = as.integer(PY),
            AF_raw = as.character(AF),
            text_raw = paste(coalesce(as.character(AB_raw), ""),
                             coalesce(as.character(TI_raw), ""),
                             coalesce(as.character(DE_raw), ""), sep = " ")) %>%
  filter(!is.na(paper_id), nzchar(paper_id), !is.na(year), !is.na(AF_raw)) %>%
  mutate(text = str_squish(str_replace_all(tolower(text_raw), "[^a-z ]", " "))) %>%
  filter(nchar(text) > 20L) %>%
  distinct(paper_id, year, AF_raw, text)

stopifnot(nrow(papers) > 0L, !anyDuplicated(papers$paper_id))

# 02. Author attribution

stage("02 | Author-document attribution")

fragments <- papers %>%
  transmute(paper_id, year, author_id = str_split(AF_raw, "\\s*;\\s*")) %>%
  unnest(author_id) %>%
  mutate(author_id = str_squish(author_id),
         valid = !is.na(author_id) & nchar(author_id) >= 3L &
           !str_detect(author_id, "^[-–—]+$") & str_detect(author_id, "\\s"))

df_long <- fragments %>%
  filter(valid) %>%
  select(paper_id, author_id, year) %>%
  distinct()

stopifnot(nrow(df_long) > 0L, !anyDuplicated(df_long[c("paper_id", "author_id")]))

flagged <- unique(fragments$paper_id[!fragments$valid])

normal_name <- function(x)
  str_squish(str_replace_all(toupper(x), "[^\\p{L}\\p{N} ]", " "))

matches <- tibble(paper_id = character(), author_id = character(), orcid = character())
if ("orcid.numbers" %in% names(raw)) {
  evidence <- bind_rows(lapply(seq_len(nrow(raw)), function(i) {
    x <- raw[["orcid.numbers"]][i]
    if (is.na(x) || !nzchar(x)) return(NULL)
    
    m <- str_match_all(x,
                       "([^/]+?)/([0-9]{4}-[0-9]{4}-[0-9]{4}-[0-9]{3}[0-9Xx])")[[1]]
    
    if (!nrow(m)) return(NULL)
    
    tibble(paper_id = as.character(raw$UT[i]),
           name = normal_name(m[, 2]), orcid = toupper(m[, 3]))
  }))
  
  if (nrow(evidence)) {
    matches <- df_long %>% mutate(name = normal_name(author_id)) %>%
      inner_join(evidence, by = c("paper_id", "name")) %>%
      distinct(paper_id, author_id, orcid)
    
  }
}

conflict_names <- matches %>% group_by(author_id) %>%
  filter(n_distinct(orcid) > 1L) %>% pull(author_id) %>% unique()
variant_names <- matches %>% group_by(orcid) %>%
  filter(n_distinct(author_id) > 1L) %>% pull(author_id) %>% unique()
identity_audit <- df_long %>% group_by(author_id) %>%
  summarise(n_papers = n(), affected_AF = any(paper_id %in% flagged), .groups = "drop") %>%
  mutate(ORCID_conflict = author_id %in% conflict_names,
         ORCID_variant = author_id %in% variant_names,
         ORCID_matched = author_id %in% matches$author_id,
         flagged_identity = affected_AF | ORCID_conflict | ORCID_variant)
clean_ids <- identity_audit$author_id[!identity_audit$flagged_identity]

# 03. Lexical representation

stage("03 | Document-feature matrix")

corp <- corpus(papers, text_field = "text")

toks <- tokens(corp, remove_punct = TRUE, remove_numbers = TRUE,
               remove_symbols = TRUE) %>%
  tokens_remove(stopwords("en")) %>%
  tokens_wordstem()

dfm0 <- dfm_trim(dfm(toks), min_docfreq = MIN_DOCFREQ)

X <- methods::as(dfm0, "dgCMatrix")
V <- ncol(X)
keyword_cols <- featnames(dfm0)

stopifnot(nrow(X) == nrow(papers), V > 0L, identical(colnames(X), keyword_cols))
stopifnot(identical(rownames(X), quanteda::docnames(dfm0)))

doc_lengths <- Matrix::rowSums(X)

stopifnot(all(doc_lengths > 0))

# 04. Individual and field profiles

stage("04 | Lexical reference profiles")

paper_scores <- df_long %>%
  arrange(author_id, year, paper_id) %>%
  mutate(doc_index = match(paper_id, papers$paper_id))

authors <- unique(paper_scores$author_id)
paper_scores$author_index <- match(paper_scores$author_id, authors)

stopifnot(!anyNA(paper_scores$doc_index), !anyNA(paper_scores$author_index))

A <- sparseMatrix(i = paper_scores$author_index,
                  j = paper_scores$doc_index, x = 1,
                  dims = c(length(authors), nrow(papers))) %*% X

alpha <- LAPLACE_ALPHA

global_profile <- Matrix::colMeans(X)
global_probs <- (global_profile + alpha) / (sum(global_profile) + V * alpha)

stopifnot(all(global_probs > 0), abs(sum(global_probs) - 1) < 1e-10,
          identical(colnames(A), colnames(X)))

log_PS <- log(global_probs)

groups <- split(seq_len(nrow(paper_scores)),
                factor(paper_scores$author_index, levels = seq_along(authors)))

lr_score <- function(Y, baseline, field_log = log_PS) {
  stopifnot(all(baseline >= 0), length(baseline) == ncol(Y))
  PNa <- (baseline + alpha) / (sum(baseline) + V * alpha)
  stopifnot(length(field_log) == ncol(Y))
  as.numeric(Y %*% (field_log - log(PNa)))
}

# 05. Log-likelihood ratios

stage("05 | Original, leave-one-out and prior-year scores")

score_cache <- cached("scores", function() {
  LR <- LR_loo <- LR_prior <- LR_sym <- rep(NA_real_, nrow(paper_scores))
  field_counts <- Matrix::colSums(X)
  sym <- (field_counts + alpha) / (sum(field_counts) + V * alpha)
  for (ii in groups) {
    Y <- X[paper_scores$doc_index[ii], , drop = FALSE]
    b <- as.numeric(A[paper_scores$author_index[ii[1]], ])
    LR[ii] <- lr_score(Y, b)
    LR_sym[ii] <- lr_score(Y, b, log(sym))
    if (length(ii) > 1L) for (j in seq_along(ii))
      LR_loo[ii[j]] <- lr_score(Y[j, , drop = FALSE], b - as.numeric(Y[j, ]))
    yy <- paper_scores$year[ii]
    for (y in unique(yy)[-1L])
      LR_prior[ii[yy == y]] <- lr_score(Y[yy == y, , drop = FALSE],
                                        Matrix::colSums(Y[yy < y, , drop = FALSE]))
  }
  stopifnot(all(is.finite(LR)), all(is.finite(LR_sym)))
  list(LR = LR, LR_loo = LR_loo, LR_prior = LR_prior, LR_sym = LR_sym, sym = sym)
})
LR <- paper_scores$LR <- score_cache$LR
LR_loo <- paper_scores$LR_loo <- score_cache$LR_loo
LR_prior <- paper_scores$LR_prior <- score_cache$LR_prior
paper_scores$LR_sym <- score_cache$LR_sym
sym_probs <- score_cache$sym
paper_scores$doc_terms <- doc_lengths[paper_scores$doc_index]

# 06. Event detection and theoretical constraints

stage("06 | Percentile-defined events")

paper_scores <- paper_scores %>%
  group_by(author_id) %>%
  mutate(tau_a = quantile(LR, EVENT_QUANTILE, type = 7),
         event = flag_events(LR)) %>%
  ungroup()

events_by_author <- paper_scores %>%
  group_by(author_id) %>%
  summarise(n_papers = n(), n_events = sum(event),
            event_rate = mean(event), .groups = "drop")

constraints <- events_by_author %>%
  mutate(theoretical_max = max_events(n_papers),
         at_max = n_events == theoretical_max)

stopifnot(all(constraints$n_events <= constraints$theoretical_max))

table_event_constraints <- constraints %>%
  group_by(n_papers) %>%
  summarise(n_authors = n(), theoretical_max = first(theoretical_max),
            observed_min = min(n_events), observed_max = max(n_events),
            observed_mean = mean(n_events), total_events = sum(n_events),
            pct_at_max = 100 * mean(at_max), .groups = "drop")

thresholds <- bind_rows(lapply(c(.90, .95, .97), function(p) {
  q <- vapply(groups, function(ii) sum(flag_events(LR[ii], p)), numeric(1))
  
  tibble(tau = p, Pct_with_event = 100 * mean(q > 0),
         Mean_events = mean(q), Total_events = sum(q),
         Theoretical_total = sum(max_events(lengths(groups), p)))
}))

# 07. Baseline sensitivity and event overlap

stage("07 | Within-author event agreement")

compare_events <- function(x, y) {
  a <- sum(x)
  b <- sum(y)
  overlap <- sum(x == 1L & y == 1L)
  union <- a + b - overlap
  
  tibble(n_evaluable = length(x), n_orig = a, n_alt = b,
         intersection = overlap, union = union,
         jaccard = if (union > 0) overlap / union else NA_real_,
         exact_agreement = all(x == y),
         both_empty = union == 0,
         expected_overlap = a * b / length(x),
         expected_exact = if (a == b) exp(-lchoose(length(x), a)) else 0)
}

overlap <- bind_rows(lapply(groups, function(ii) {
  d <- paper_scores[ii, ]
  if (nrow(d) < 2L) return(NULL)
  
  bind_rows(lapply(c("LOO", "prior_years"), function(method) {
    x <- if (method == "LOO") d$LR_loo else d$LR_prior
    ok <- is.finite(x)
    if (sum(ok) < 2L) return(NULL)
    
    # Both thresholds are estimated on the same eligible documents.
    
    compare_events(flag_events(d$LR[ok]), flag_events(x[ok])) %>%
      mutate(author_id = d$author_id[1], baseline = method,
             rho = safe_cor(d$LR[ok], x[ok]), .before = 1)
  }))
}))

if (nrow(overlap)) {
  table_baseline_overlap <- overlap %>%
    group_by(baseline) %>%
    summarise(n_authors = n(), n_both_empty = sum(both_empty),
              mean_jaccard = safe_mean(jaccard),
              exact_agreement = mean(exact_agreement),
              expected_exact = mean(expected_exact),
              observed_overlap = sum(intersection),
              expected_overlap = sum(expected_overlap),
              mean_within_author_rho = safe_mean(rho), .groups = "drop")
  
}

set.seed(1)

idx <- if (nrow(paper_scores) <= LOO_SAMPLE_N) seq_len(nrow(paper_scores)) else
  sample.int(nrow(paper_scores), LOO_SAMPLE_N)

loo_sample <- LR_loo[idx]

for (j in which(!is.finite(loo_sample)))
  loo_sample[j] <- lr_score(X[paper_scores$doc_index[idx[j]], , drop = FALSE],
                            rep(0, V))

appendix_LOO <- tibble(test = "Leave-one-out author baseline",
                       spearman_rho = safe_cor(LR[idx], loo_sample),
                       n_sample = length(idx),
                       n_singleton_uniform_reference = sum(!is.finite(LR_loo[idx])),
                       spearman_rho_non_singleton = safe_cor(LR[idx], LR_loo[idx]))

pre_event <- bind_rows(lapply(groups, function(ii) {
  d <- paper_scores[ii, ]
  ev <- which(d$event == 1L)
  if (!length(ev) || ev[1] == 1L) return(NULL)
  
  Y <- X[d$doc_index, , drop = FALSE]
  baseline <- Matrix::colSums(Y[seq_len(ev[1] - 1L), , drop = FALSE])
  post <- seq.int(ev[1], nrow(d))
  
  tibble(author_id = d$author_id[1], paper_id = d$paper_id[post],
         LR = d$LR[post], event = d$event[post],
         LR_pre = lr_score(Y[post, , drop = FALSE], baseline))
}))

if (nrow(pre_event)) {
  event_pairs <- pre_event %>% filter(event == 1L)
  
  record(tibble(test = "Pre-event author baseline",
                spearman_rho = safe_cor(event_pairs$LR, event_pairs$LR_pre),
                n_event_papers_compared = nrow(event_pairs)),
         "appendix_pre_event_baseline")
  
  pre_overlap <- pre_event %>% group_by(author_id) %>%
    filter(n() >= 2L) %>%
    group_modify(~ compare_events(flag_events(.x$LR), flag_events(.x$LR_pre))) %>%
    ungroup()
  
}

# 08. Temporal organisation and permutation tests

stage("08 | Conditional temporal likelihood-ratio tests")

timing_allocation_cache <- new.env(hash = TRUE, parent = emptyenv())
timing_test <- function(year, event, B = TIMING_REPS, ridge = FALSE, reuse = FALSE) {
  n <- length(event)
  m <- sum(event)
  yy <- sort(unique(year))
  ny <- length(yy)
  
  empty <- tibble(n_years = ny, n_events = m, dev_diff = NA_real_,
                  p_value = NA_real_, p_perm = NA_real_,
                  method = "not_evaluable", n_null = 0L, n_failed = 0L)
  
  if (ny < 5L || m == 0L || m == n) return(empty)
  
  slots <- match(year, yy)
  exposure <- tabulate(slots, nbins = ny)
  M0 <- matrix(1, ny, 1)
  M1 <- cbind(1, ns(yy, df = POISSON_NS_DF))
  
  Z <- scale(M1[, -1, drop = FALSE])
  stat <- function(z) {
    if (ridge) {
      # Profile out intercept; fixed ridge on standardised spline coefficients.
      # The same strictly convex objective is used for every allocation.
      fn <- function(b, grad = FALSE) {
        eta <- as.numeric(Z %*% b) + log(exposure)
        a <- max(eta); w <- exp(eta - a); pr <- w / sum(w)
        if (grad) return(as.numeric(crossprod(Z, m * pr - z)) + RIDGE_LAMBDA * b)
        m * (a + log(sum(w))) - sum(z * eta) + RIDGE_LAMBDA * sum(b^2) / 2
      }
      fit <- tryCatch(optim(rep(0, ncol(Z)), fn,
                            gr = function(b) fn(b, TRUE), method = "BFGS",
                            control = list(maxit = 1000, reltol = 1e-12)), error = function(e) NULL)
      if (is.null(fit) || !is.finite(fit$value)) return(NA_real_)
      if (max(abs(fn(fit$par, TRUE))) > 1e-5) {
        fit2 <- tryCatch(nlminb(fit$par, fn, gradient = function(b) fn(b, TRUE),
                                control = list(iter.max = 1000, eval.max = 2000, rel.tol = 1e-12)), error = function(e) NULL)
        if (is.null(fit2) || max(abs(fn(fit2$par, TRUE))) > 1e-5) return(NA_real_)
        fit$value <- fit2$objective
      }
      return(max(0, 2 * (fn(rep(0, ncol(Z))) - fit$value)))
    }
    tryCatch({
      f0 <- suppressWarnings(glm.fit(M0, z, offset = log(exposure),
                                     family = poisson(), control = glm.control(maxit = 100, epsilon = 1e-10)))
      f1 <- suppressWarnings(glm.fit(M1, z, offset = log(exposure),
                                     family = poisson(), control = glm.control(maxit = 100, epsilon = 1e-10)))
      
      if (!f0$converged || !f1$converged) return(NA_real_)
      max(0, f0$deviance - f1$deviance)
    }, error = function(e) NA_real_)
  }
  
  key_template <- paste(c(as.integer(ridge),m,year),collapse=",")
  if (reuse && exists(key_template,envir=timing_allocation_cache,inherits=FALSE)) {
    cache <- get(key_template,envir=timing_allocation_cache,inherits=FALSE)
  } else {
    cache <- new.env(hash=TRUE,parent=emptyenv())
    if(reuse)assign(key_template,cache,envir=timing_allocation_cache)
  }
  allocation <- function(i) {
    z <- tabulate(slots[i], nbins = ny)
    key <- paste(z, collapse = ",")
    
    if (!exists(key, envir = cache, inherits = FALSE))
      assign(key, stat(z), envir = cache)
    
    get(key, envir = cache, inherits = FALSE)
  }
  
  obs <- allocation(which(event == 1L))
  
  if (!is.finite(obs)) {
    empty$method <- "observed_fit_failed"
    return(empty)
  }
  
  exact <- lchoose(n, m) <= log(EXACT_LIMIT)
  
  if(exact && reuse && exists(".exact_null",envir=cache,inherits=FALSE)) {
    null <- get(".exact_null",envir=cache,inherits=FALSE)
  } else {
    null <- if (exact) combn(n,m,FUN=allocation) else replicate(B,allocation(sample.int(n,m)))
    if(exact && reuse)assign(".exact_null",null,envir=cache)
  }
  
  failures <- sum(!is.finite(null))
  
  p <- if (failures > 0L) NA_real_ else if (exact)
    mean(null >= obs - 1e-8) else mc_p(obs, null)
  
  tibble(n_years = ny, n_events = m, dev_diff = obs,
         p_value = if (ridge) NA_real_ else pchisq(obs, df = qr(M1)$rank - qr(M0)$rank, lower.tail = FALSE),
         p_perm = p, method = if (exact) "exact" else "Monte Carlo",
         n_null = length(null), n_failed = failures)
}

fit_timing <- function(d, ridge = FALSE, seed = 410L) {
  set.seed(seed)
  g <- split(seq_len(nrow(d)), d$author_id)
  ans <- bind_rows(lapply(g, function(ii) {
    z <- d[ii, ]
    if (n_distinct(z$year) < 5L || sum(z$event) == 0L) return(NULL)
    timing_test(z$year, z$event, ridge = ridge) %>%
      mutate(author_id = z$author_id[1], n_papers = nrow(z),
             p_lower_bound = exp(-lchoose(nrow(z), sum(z$event))), .before = 1)
  }))
  if (!nrow(ans)) return(tibble(author_id = character(), n_papers = integer(),
                                n_years = integer(), n_events = integer(), p_lower_bound = numeric(),
                                dev_diff = numeric(), p_value = numeric(), p_perm = numeric(), method = character(),
                                n_null = integer(), n_failed = integer(), p_adj_fdr = numeric(), p_perm_fdr = numeric()))
  ans %>% mutate(p_adj_fdr = p.adjust(p_value, "BH"), p_perm_fdr = p.adjust(p_perm, "BH"))
}
poisson_fits <- cached("poisson_primary", function() fit_timing(paper_scores))
poisson_ridge <- cached("poisson_ridge", function() fit_timing(paper_scores, ridge = TRUE))

# 09. Alternative detection of sustained shifts

stage("09 | Non-directional thematic change")

jsd <- function(p, q) {
  stopifnot(sum(p) > 0, sum(q) > 0, all(p >= 0), all(q >= 0))
  p <- p / sum(p)
  q <- q / sum(q)
  m <- (p + q) / 2
  .5 * (sum(p[p > 0] * log2(p[p > 0] / m[p > 0])) +
          sum(q[q > 0] * log2(q[q > 0] / m[q > 0])))
}

stopifnot(abs(jsd(c(1, 0), c(0, 1)) - 1) < 1e-12)

scan_shift <- function(Y, cuts) {
  # Only the documents entering or leaving a segment change the counts.
  total <- colSums(Y)
  before <- colSums(Y[seq_len(cuts[1]), , drop = FALSE])
  values <- numeric(length(cuts)); values[1] <- jsd(before, total - before)
  if (length(cuts) > 1L) for (j in 2:length(cuts)) {
    before <- before + colSums(Y[seq.int(cuts[j-1L]+1L, cuts[j]), , drop = FALSE])
    values[j] <- jsd(before, total - before)
  }
  c(stat = max(values), cut = cuts[which.max(values)])
}

perm_indices <- function(x) {
  if (length(x) == 1L) return(matrix(x, nrow = 1L))
  do.call(rbind, lapply(seq_along(x), function(i)
    cbind(x[i], perm_indices(x[-i]))))
}

shift_test <- function(Y, year, B = SHIFT_REPS, detection_only = FALSE) {
  n <- nrow(Y)
  
  empty <- tibble(n = n, n_cuts = 0L, stat = NA_real_, cut = NA_integer_,
                  p_shift = NA_real_, direction_delta = NA_real_,
                  method = "not_evaluable", n_null = 0L, p_lower_bound = NA_real_)
  
  if (n < 2L * MIN_SEGMENT || any(rowSums(Y) == 0)) return(empty)
  
  cuts <- seq.int(MIN_SEGMENT, n - MIN_SEGMENT)
  cuts <- cuts[year[cuts] < year[cuts + 1L]]
  
  if (!length(cuts)) return(empty)
  
  # At the observed maximiser, all arrangements of its two segments tie or exceed.
  bound <- min(exp(-lchoose(n, cuts)) * ifelse(2L * cuts == n, 2, 1))
  empty$p_lower_bound <- bound
  if (detection_only && n <= 6L && bound > TEST_ALPHA) {
    empty$method <- "structurally_nonrejectable"; empty$n_cuts <- length(cuts)
    return(empty)
  }
  Z <- as.matrix(Y[, colSums(Y) > 0, drop = FALSE])
  obs <- scan_shift(Z, cuts)
  
  exact <- n <= 6L
  
  # In simulation only, stop once rejection is impossible for the pre-fixed B.
  # No approximate p-value is manufactured from the truncated reference distribution.
  if (detection_only && !exact) {
    null <- numeric(B); n_draw <- 0L; n_ge <- 0L
    for (j in seq_len(B)) {
      null[j] <- scan_shift(Z[sample.int(n),,drop=FALSE],cuts)["stat"]
      n_draw <- j; n_ge <- n_ge+as.integer(null[j]>=obs["stat"]-1e-8)
      if((1+n_ge)/(B+1)>TEST_ALPHA)break
    }
    if(n_draw<B) {
      empty$method <- "MC_decision_nonreject"; empty$n_cuts <- length(cuts)
      empty$stat <- unname(obs["stat"]); empty$cut <- as.integer(obs["cut"])
      empty$n_null <- n_draw;return(empty)
    }
  } else {
    null <- if (exact) apply(perm_indices(seq_len(n)),1,function(o)
      scan_shift(Z[o,,drop=FALSE],cuts)["stat"]) else
        replicate(B,scan_shift(Z[sample.int(n),,drop=FALSE],cuts)["stat"])
  }
  p <- if (exact) mean(null >= obs["stat"] - 1e-8) else mc_p(obs["stat"], null)
  
  k <- as.integer(obs["cut"])
  before <- colSums(Y[seq_len(k), , drop = FALSE])
  after <- colSums(Y[seq.int(k + 1L, n), , drop = FALSE])
  
  tibble(n = n, n_cuts = length(cuts), stat = unname(obs["stat"]),
         cut = k, p_shift = p,
         direction_delta = jsd(after, global_probs) - jsd(before, global_probs),
         method = if (exact) "exact" else "Monte Carlo",
         n_null = length(null), p_lower_bound = bound)
}

set.seed(510)

shift_results <- cached("shift_primary", function() bind_rows(lapply(groups, function(ii) {
  if (length(ii) < 2L * MIN_SEGMENT) return(NULL)
  
  d <- paper_scores[ii, ]
  shift_test(X[d$doc_index, , drop = FALSE], d$year) %>%
    mutate(author_id = d$author_id[1],
           change_year_before = if (is.na(cut)) NA_integer_ else d$year[cut],
           change_year_after = if (is.na(cut)) NA_integer_ else d$year[cut + 1L],
           .before = 1)
})))

if (nrow(shift_results)) {
  shift_results <- events_by_author %>%
    select(author_id, n_papers) %>%
    left_join(shift_results, by = "author_id")
  
  ok <- is.finite(shift_results$p_shift)
  shift_results$p_shift_fdr <- NA_real_
  shift_results$p_shift_fdr[ok] <- p.adjust(shift_results$p_shift[ok], "BH")
  
  shift_results <- shift_results %>%
    mutate(detected = p_shift <= TEST_ALPHA,
           detected_fdr = p_shift_fdr <= TEST_ALPHA)
  
  table_sustained_shifts <- shift_results %>%
    group_by(n_papers) %>%
    summarise(n_authors = n(), n_evaluable = sum(is.finite(p_shift)),
              n_detected = sum(detected, na.rm = TRUE),
              n_detected_fdr = sum(detected_fdr, na.rm = TRUE),
              .groups = "drop")
  
}

# 10. Sensitivity of the SDT decision rule
stage("10 | SDT score sensitivity")

paper_scores <- paper_scores %>% mutate(
  LR_per_term = LR / doc_terms,
  LR_sym_per_term = LR_sym / doc_terms)
label_scores <- function(x) {
  z <- integer(length(x))
  for (ii in groups) {
    ok <- ii[is.finite(x[ii])]
    if (length(ok)) z[ok] <- flag_events(x[ok])
  }
  z
}
score_specs <- list(primary = paper_scores$LR,
                    per_term = paper_scores$LR_per_term, symmetric = paper_scores$LR_sym,
                    symmetric_per_term = paper_scores$LR_sym_per_term, LOO = paper_scores$LR_loo)
labels <- lapply(score_specs, label_scores)
stopifnot(identical(labels$primary, paper_scores$event))
for (nm in names(labels)) paper_scores[[paste0("event_", nm)]] <- labels[[nm]]

sdt_by_author <- bind_rows(lapply(names(labels), function(nm) {
  bind_rows(lapply(groups[lengths(groups) >= 2L], function(ii) {
    a <- paper_scores$event[ii]; b <- labels[[nm]][ii]
    compare_events(a,b) %>% mutate(specification = nm,
                                   author_id = paper_scores$author_id[ii[1]], n_papers = length(ii),
                                   score_rho = safe_cor(paper_scores$LR[ii], score_specs[[nm]][ii]), .before = 1)
  }))
}))
record(sdt_by_author %>% group_by(specification) %>% summarise(
  n_authors = n(), n_events = sum(n_alt), shared = sum(intersection),
  pooled_jaccard = if (sum(union)>0) sum(intersection)/sum(union) else NA_real_,
  mean_jaccard = safe_mean(jaccard), exact_agreement = mean(exact_agreement),
  expected_exact = mean(expected_exact), mean_rho = safe_mean(score_rho),
  .groups = "drop"), "SDT_sensitivity_summary")
record(sdt_by_author %>% group_by(specification, n_papers) %>% summarise(
  n_authors = n(), exact_agreement = mean(exact_agreement),
  expected_exact = mean(expected_exact), mean_jaccard = safe_mean(jaccard), .groups = "drop"),
  "SDT_sensitivity_by_density")
length_checks <- bind_rows(lapply(names(score_specs), function(nm) {
  x <- score_specs[[nm]]; e <- labels[[nm]]
  ii <- unlist(groups[lengths(groups)>=2L], use.names=FALSE)
  min_doc <- ave(paper_scores$doc_terms, paper_scores$author_id, FUN=min)
  tibble(specification=nm, n_finite=sum(is.finite(x)),
         n_positive=sum(x>0,na.rm=TRUE), n_events=sum(e),
         rho_all=safe_cor(x,paper_scores$doc_terms),
         rho_non_singleton=safe_cor(x[ii],paper_scores$doc_terms[ii]),
         mean_within_author_rho=safe_mean(vapply(groups[lengths(groups)>=2L],
                                                 function(j) safe_cor(x[j],paper_scores$doc_terms[j]), numeric(1))),
         events_at_min_length=sum(e==1L & paper_scores$doc_terms==min_doc),
         event_mean_length=safe_mean(paper_scores$doc_terms[ii][e[ii]==1L]),
         non_event_mean_length=safe_mean(paper_scores$doc_terms[ii][e[ii]==0L]))
}))

# 11. Aggregate timing and coauthorship
stage("11 | Conditional cumulative timing and identity sensitivity")
# Disjoint full histories selected without using the event labels or lexical scores.
set.seed(761)
used <- new.env(hash=TRUE,parent=emptyenv()); disjoint_ids <- character()
eligible_g <- which(lengths(groups)>=2L)
# Prioritise longer histories, randomise ties independently of outcomes.
for (g in eligible_g[order(-lengths(groups)[eligible_g],runif(length(eligible_g)))]) {
  ii <- groups[[g]]; ids <- paper_scores$paper_id[ii]
  if (!any(vapply(ids, exists, logical(1), envir=used, inherits=FALSE))) {
    disjoint_ids <- c(disjoint_ids,paper_scores$author_id[ii[1]])
    for (id in ids) assign(id, TRUE, envir=used)
  }
}
stopifnot(!anyDuplicated(paper_scores$paper_id[paper_scores$author_id %in% disjoint_ids]))

curve_test <- function(d, B=CURVE_REPS, seed=620L, min_n=min(FAVORABLE_KS)) {
  d <- d %>% group_by(author_id) %>% filter(n() >= min_n) %>%
    mutate(elapsed=year-min(year)) %>% ungroup()
  g <- split(seq_len(nrow(d)),d$author_id); m <- sum(d$event)
  empty <- list(curve=tibble(), summary=tibble(n_authors=length(g),n_units=nrow(d),
                                               n_events=m,statistic=NA_real_,p_global=NA_real_,critical=NA_real_,reps=0L,
                                               max_signed_gap=NA_real_,gap_year=NA_integer_),null=numeric())
  if (!nrow(d) || m==0L) return(empty)
  grid <- seq.int(0,max(d$elapsed)); slots <- match(d$elapsed,grid)
  curve <- function(e) cumsum(tabulate(slots[e==1L],nbins=length(grid)))/m
  w <- numeric(nrow(d)); for (ii in g) w[ii] <- mean(d$event[ii])
  expected <- cumsum(vapply(seq_along(grid),function(j)sum(w[slots==j]),numeric(1)))/m
  obs <- curve(d$event); set.seed(seed)
  Dnull <- replicate(B,{
    e <- d$event
    for (ii in g) e[ii] <- e[ii][sample.int(length(ii))]
    max(abs(curve(e)-expected))
  })
  Dobs <- max(abs(obs-expected)); k <- ceiling((B+1)*(1-TEST_ALPHA))
  critical <- if(k<=B) sort(Dnull)[k] else Inf
  j <- which.max(abs(obs-expected))
  list(curve=tibble(elapsed=grid,observed=obs,expected=expected,
                    lo=pmax(0,expected-critical),hi=pmin(1,expected+critical)),
       summary=tibble(n_authors=length(g),n_units=nrow(d),n_events=m,statistic=Dobs,
                      p_global=mc_p(Dobs,Dnull),critical=critical,reps=B,
                      max_signed_gap=obs[j]-expected[j],gap_year=grid[j]),null=Dnull)
}

spec_data <- function(nm) {
  d <- paper_scores
  if(nm %in% names(labels)) d$event <- labels[[nm]]
  else if(nm=="identity_screened") d <- d[d$author_id %in% clean_ids,]
  else if(nm=="document_disjoint") d <- d[d$author_id %in% disjoint_ids,]
  else stop("Unknown specification: ",nm)
  d
}
all_specs <- c(names(labels),"identity_screened","document_disjoint")
for (nm in c("identity_screened","document_disjoint")) {
  ids <- if(nm=="identity_screened")clean_ids else disjoint_ids
  z <- shift_results %>% filter(author_id %in% ids) %>%
    mutate(p_shift_fdr=p.adjust(p_shift,"BH"),detected_fdr=p_shift_fdr<=TEST_ALPHA)
  record(z,paste0("sustained_shifts_",nm))
  record(overlap %>% filter(author_id %in% ids) %>% group_by(baseline) %>%
           summarise(n_authors=n(),mean_jaccard=safe_mean(jaccard),exact_agreement=mean(exact_agreement),
                     expected_exact=mean(expected_exact),.groups="drop"),paste0("baseline_overlap_",nm))
}

curve_results <- setNames(vector("list",length(all_specs)),all_specs)
for(nm in all_specs) {
  stage(paste("11 | Timing |",nm)); d <- spec_data(nm)
  curve_results[[nm]] <- cached(paste0("curve_",nm),function()curve_test(d))
  if(nm=="primary") f <- poisson_fits
  else if(nm %in% c("identity_screened","document_disjoint")) {
    f <- poisson_fits %>% filter(author_id %in% d$author_id) %>%
      mutate(p_adj_fdr=p.adjust(p_value,"BH"),p_perm_fdr=p.adjust(p_perm,"BH"))
  } else f <- cached(paste0("timing_",nm),function()fit_timing(d))
  record(f,paste0("poisson_",nm))
}
curve_primary <- curve_results$primary

# 12. TF-IDF, GMM and Markov
stage("12 | Post-event thematic states and conditional Markov models")
post_sample <- function(d) {
  d %>% group_by(author_id) %>% arrange(year,paper_id,.by_group=TRUE) %>%
    mutate(first_event_pos=if(any(event==1L))which(event==1L)[1] else NA_integer_) %>%
    filter(!is.na(first_event_pos), if(INCLUDE_EVENT_PAPER)row_number()>=first_event_pos
           else row_number()>first_event_pos) %>% ungroup()
}
fit_states <- function(d, G=GMM_G_RANGE) {
  post <- post_sample(d)
  if(nrow(post)<MIN_POSTEVENT_DOC) return(list(status="insufficient_post_event_documents"))
  Y <- dfm0[post$doc_index,]; tf <- dfm_weight(Y,scheme="logcount")
  bin <- Y; bin@x[bin@x>0] <- 1
  idf <- log(nrow(Y)/pmax(Matrix::colSums(bin),1))
  tfidf <- methods::as(tf,"dgCMatrix") %*% Matrix::Diagonal(x=as.numeric(idf))
  if(min(dim(tfidf))<=SVD_DIM) return(list(status="insufficient_matrix_rank"))
  set.seed(123)
  sv <- irlba::irlba(tfidf,nv=SVD_DIM,work=150,maxit=1000)
  Z <- sv$u %*% diag(sv$d,nrow=SVD_DIM)
  b <- mclust::mclustBIC(Z,G=G)
  fit <- mclust::Mclust(Z,x=b)
  if(is.null(fit$classification)||anyNA(fit$classification)) stop("GMM classification failed")
  post$state <- as.integer(fit$classification)
  bt <- as.data.frame(as.table(as.matrix(b)),stringsAsFactors=FALSE)
  names(bt) <- c("G","model","BIC")
  bt$G <- as.integer(as.character(bt$G)); bt$BIC <- as.numeric(bt$BIC)
  list(status="ok",post=post, K=as.integer(fit$G),model=fit$modelName,
       BIC=fit$bic,bic_table=as_tibble(bt),upper_boundary=fit$G==max(G),
       singular_values=sv$d)
}
# Preserve all K fitted states even if a sensitivity subset has no outgoing transitions.
markov_model <- function(C) {
  P <- sweep(C+alpha,1,rowSums(C+alpha),"/")
  ee <- eigen(t(P)); pi <- Re(ee$vectors[,which.min(Mod(ee$values-1))]); pi <- pi/sum(pi)
  stopifnot(max(abs(rowSums(P)-1))<1e-9,abs(sum(pi)-1)<1e-9,
            max(abs(as.numeric(pi%*%P)-pi))<1e-8,all(pi>=-1e-9))
  list(P=P,pi=pi,stats=c(max_stationary_mass=max(pi),max_self_transition=max(diag(P))))
}
make_sequences <- function(post) {
  z <- post %>% select(author_id,year,paper_id,state) %>% arrange(author_id,year,paper_id) %>%
    group_by(author_id) %>% filter(n()>=MARKOV_MIN_SEQ) %>% ungroup()
  g <- split(seq_len(nrow(z)),factor(z$author_id,levels=unique(z$author_id)))
  len <- lengths(g); starts <- if(length(len)) cumsum(c(1L,head(len,-1L))) else integer()
  from <- unlist(lapply(g,function(ii)head(ii,-1L)),use.names=FALSE)
  to <- from+1L
  list(z=z,g=g,len=len,starts=starts,from=from,to=to,
       cross=z$year[to]>z$year[from])
}
# Independent Fisher-Yates permutations within each sequence. Reusable position arrays.
make_markov_perms <- function(S,B,fix_first=FALSE) {
  out <- matrix(rep(seq_len(nrow(S$z)),B),nrow=nrow(S$z),ncol=B)
  for (L in unique(S$len)) {
    st <- S$starts[S$len==L]; ng <- length(st); nr <- ng*B
    lower <- if(fix_first)2L else 1L
    if(L<=lower)next
    p <- matrix(rep(seq_len(L),each=nr),nrow=nr,ncol=L)
    row <- seq_len(nr)
    for(j in seq.int(L,lower+1L)) {
      k <- sample.int(j-lower+1L,nr,replace=TRUE)+lower-1L
      v <- p[row+(k-1L)*nr]; p[row+(k-1L)*nr] <- p[,j]; p[,j] <- v
    }
    for(j in seq_len(L)) out[st+j-1L,] <- matrix(p[,j]+rep(st-1L,B),nrow=ng,ncol=B)
  }
  out
}
trans_counts <- function(st,S,K,cross_year=FALSE) {
  keep <- if(cross_year) S$cross else rep(TRUE,length(S$from))
  f <- S$from[keep]; t <- S$to[keep]
  matrix(tabulate(st[f]+(st[t]-1L)*K,nbins=K*K),K,K)
}
markov_stats <- function(st,S,K,cross_year=FALSE) markov_model(trans_counts(st,S,K,cross_year))$stats
# The maximum is re-estimated under each permutation, avoiding a post-hoc chosen state test.
markov_test <- function(S,K,B=MARKOV_REPS) {
  st <- S$z$state; nulls <- list(); sums <- list()
  if(length(S$g)<MARKOV_MIN_AUTH || !length(S$from)) return(list(summary=tibble(),nulls=list()))
  for(fix in c(FALSE,TRUE)) {
    if(fix && !INCLUDE_EVENT_PAPER)next
    set.seed(if(fix)202L else 2L)
    perm <- make_markov_perms(S,B,fix)
    for(cross in c(FALSE,TRUE)) {
      if(cross && !any(S$cross))next
      nm <- if(fix && cross)"fixed_first_cross_year" else if(fix)"fixed_first" else if(cross)"cross_year" else "all_positions"
      obs <- markov_stats(st,S,K,cross)
      nul <- t(vapply(seq_len(B),function(j)markov_stats(st[perm[,j]],S,K,cross),numeric(2)))
      colnames(nul) <- names(obs); nulls[[nm]] <- as_tibble(nul)
      sums[[nm]] <- tibble(condition=nm,stat=names(obs),observed=as.numeric(obs),
                           null_mean=colMeans(nul),null_sd=apply(nul,2,sd),null_q025=apply(nul,2,quantile,.025),
                           null_q975=apply(nul,2,quantile,.975),excess=as.numeric(obs)-colMeans(nul),
                           n_ge=colSums(sweep(nul,2,obs-1e-8,">=")),
                           p_empirical=vapply(seq_along(obs),function(j)mc_p(obs[j],nul[,j]),numeric(1)),
                           reps=B,n_authors=length(S$g),n_transitions=if(cross)sum(S$cross) else length(S$from))
    }
    rm(perm)
  }
  list(summary=bind_rows(sums),nulls=nulls)
}
markov_outputs <- function(post,K,nm,B=MARKOV_REPS) {
  S <- make_sequences(post); C <- trans_counts(S$z$state,S,K)
  stopifnot(sum(C)==sum(pmax(S$len-1L,0L)))
  model <- markov_model(C)
  rawP <- sweep(C,1,ifelse(rowSums(C)>0,rowSums(C),NA_real_),"/")
  pairs <- tibble(author_id=S$z$author_id[S$from],
                  from_doc=S$z$paper_id[S$from],to_doc=S$z$paper_id[S$to],
                  from=S$z$state[S$from],to=S$z$state[S$to],cross_year=S$cross)
  contributors <- pairs %>% group_by(from,to) %>% summarise(n_authors=n_distinct(author_id),
                                                            n_unique_pairs=n_distinct(from_doc,to_doc),.groups="drop")
  tt <- as_tibble(expand.grid(from=seq_len(K),to=seq_len(K))) %>%
    mutate(count=as.vector(C),p_raw=as.vector(rawP),p_smoothed=as.vector(model$P)) %>%
    left_join(contributors,by=c("from","to")) %>%
    mutate(across(c(n_authors,n_unique_pairs),~coalesce(.x,0L)))
  stopifnot(sum(tt$count)==nrow(pairs),all(tt$n_authors<=tt$count),all(tt$n_unique_pairs<=tt$count))
  unique_pairs <- pairs %>% distinct(from_doc,to_doc,from,to)
  C_unique <- matrix(tabulate(unique_pairs$from+(unique_pairs$to-1L)*K,nbins=K*K),K,K)
  # Unique pairs are descriptive: no invalid independent-permutation p-value is assigned.
  audit <- tibble(n_authors=length(S$g),n_transitions=nrow(pairs),
                  within_year=sum(!S$cross),cross_year=sum(S$cross),n_length_two=sum(S$len==2L),
                  n_permutable_fixed_first=sum(vapply(S$g,function(ii)n_distinct(S$z$state[ii[-1]])>1L,logical(1))),
                  n_unique_document_pairs=n_distinct(pairs$from_doc,pairs$to_doc),
                  n_unique_pair_state_combinations=nrow(unique_pairs),
                  n_states_no_outgoing=sum(rowSums(C)==0),
                  max_pair_multiplicity=if(nrow(pairs))max((pairs %>% dplyr::count(from_doc,to_doc))$n) else 0L)
  tests <- cached(paste0("markov_null_",nm),function()markov_test(S,K,B))
  state_table <- tibble(state=seq_len(K),stationary_mass=model$pi,persistence=diag(model$P),
                        outgoing=rowSums(C),self_count=diag(C),persistence_raw=diag(rawP)) %>% arrange(desc(stationary_mass))
  record(tibble(state=seq_len(K),outgoing=rowSums(C_unique),self_count=diag(C_unique),
                persistence_smoothed=diag(markov_model(C_unique)$P)),paste0("unique_pair_descriptive_",nm))
  list(S=S,C=C,model=model,tt=tt,audit=audit,tests=tests,state_table=state_table)
}

mini <- list(z=tibble(state=c(1L,2L,1L,2L,2L)),len=c(3L,2L),starts=c(1L,4L),
             from=c(1L,2L,4L),to=c(2L,3L,5L),cross=c(TRUE,FALSE,TRUE))
stopifnot(identical(unname(trans_counts(mini$z$state,mini,2L)),matrix(c(0L,1L,1L,1L),2L)))
set.seed(51); pp <- make_markov_perms(mini,30L,TRUE)
stopifnot(all(pp[1,]==1L),all(pp[4,]==4L),all(apply(pp,2,function(z)identical(sort(z),1:5))),
          all(pp[2:3,] %in% 2:3),all(pp[5,]==5L))
rm(mini,pp)

model_specs <- names(labels)
fits <- setNames(vector("list",length(model_specs)),model_specs)
markov_results <- list(); gmm_summary <- list()
for(nm in model_specs) {
  stage(paste("12 | GMM and Markov |",nm))
  fits[[nm]] <- cached(paste0("gmm_",nm),function() {
    if(nm=="primary")fit_states(spec_data(nm)) else
      tryCatch(fit_states(spec_data(nm)),error=function(e)list(status="error",error=conditionMessage(e)))
  })
  fit <- fits[[nm]]
  if(fit$status!="ok") {gmm_summary[[nm]] <- tibble(specification=nm,status=fit$status,error=if(is.null(fit$error))NA_character_ else fit$error);next}
  gmm_summary[[nm]] <- tibble(specification=nm,status="ok",G=fit$K,model=fit$model,
                              BIC=fit$BIC,upper_boundary=fit$upper_boundary,n_author_documents=nrow(fit$post),
                              n_unique_documents=n_distinct(fit$post$paper_id))
  markov_results[[nm]] <- markov_outputs(fit$post,fit$K,nm,if(nm=="primary")MARKOV_REPS else SENS_MARKOV_REPS)
}
primary_fit <- fits$primary; stopifnot(primary_fit$status=="ok")
stage("12 | Expanded GMM search (1-15)")
expanded <- cached("gmm_expanded",function()tryCatch(fit_states(paper_scores,GMM_EXT_RANGE),
                                                     error=function(e)list(status="error",error=conditionMessage(e))))
if(expanded$status=="ok") {
  gmm_summary$expanded <- tibble(specification="expanded",status="ok",G=expanded$K,model=expanded$model,
                                 BIC=expanded$BIC,upper_boundary=expanded$upper_boundary,n_author_documents=nrow(expanded$post),
                                 n_unique_documents=n_distinct(expanded$post$paper_id),
                                 ARI_vs_primary=mclust::adjustedRandIndex(primary_fit$post$state,expanded$post$state))
  markov_results$expanded <- markov_outputs(expanded$post,expanded$K,"expanded",SENS_MARKOV_REPS)
} else gmm_summary$expanded <- tibble(specification="expanded",status=expanded$status,
                                      error=if(is.null(expanded$error))NA_character_ else expanded$error)
for(nm in c("identity_screened","document_disjoint","strict_later_year")) {
  stage(paste("12 | Markov subset |",nm))
  post <- primary_fit$post
  if(nm=="identity_screened")post <- post[post$author_id %in% clean_ids,]
  if(nm=="document_disjoint")post <- post[post$author_id %in% disjoint_ids,]
  if(nm=="strict_later_year")post <- post %>% group_by(author_id) %>%
    filter(row_number()==1L | year>first(year)) %>% ungroup()
  markov_results[[nm]] <- markov_outputs(post,primary_fit$K,nm,SENS_MARKOV_REPS)
}
main_m <- markov_results$primary; K <- primary_fit$K
transition_table <- main_m$tt

appendix_Favorable <- bind_rows(lapply(FAVORABLE_KS, function(k) {
  d <- events_by_author %>% filter(n_papers >= k)
  f <- poisson_fits %>% filter(author_id %in% d$author_id)
  
  tibble(subset = paste0("authors_with_n_papers_ge_", k),
         n_authors = nrow(d), pct_with_event = 100 * safe_mean(d$n_events > 0),
         max_events = if (nrow(d)) max(d$n_events) else NA_integer_,
         poisson_n_tested = nrow(f),
         poisson_min_p = if (any(is.finite(f$p_value)))
           min(f$p_value, na.rm = TRUE) else NA_real_,
         poisson_min_perm_p = if (any(is.finite(f$p_perm)))
           min(f$p_perm, na.rm = TRUE) else NA_real_)
}))

# 13. Figures

stage("13 | Publication density")

fig1 <- ggplot(events_by_author, aes(n_papers)) +
  stat_ecdf(geom = "step", linewidth = .9) +
  geom_vline(xintercept = FAVORABLE_KS, linetype = "dashed", colour = "grey55") +
  scale_x_log10(breaks = c(1, 2, 5, 10, 20, 38)) +
  scale_y_continuous(labels = scales::percent) +
  labs(x = "Publications per nominal author (log scale)",
       y = "Cumulative proportion of authors",
       caption = NULL) +
  theme_apa

stage("13 | Cumulative event accumulation")

fd <- curve_primary$curve
if (nrow(fd)) {
  ribbon <- fd[rep(seq_len(nrow(fd)), each = 2L), ]
  ribbon$elapsed <- c(fd$elapsed[1], rep(fd$elapsed[-1], each = 2L), tail(fd$elapsed, 1))
  fig3 <- ggplot(fd, aes(elapsed)) +
    geom_ribbon(data = ribbon, aes(ymin = lo, ymax = hi), fill = "grey85") +
    geom_step(aes(y = expected), linetype = "dashed", colour = "grey40") +
    geom_step(aes(y = observed), linewidth = .9) +
    scale_y_continuous(labels = scales::percent, limits = c(0, 1)) +
    labs(x = "Years since first observed publication", y = "Cumulative proportion of events") + theme_apa
}

stage("13 | Thematic transition probabilities")

fig4 <- ggplot(transition_table,
               aes(factor(to), factor(from, levels = rev(seq_len(K))),
                   fill = p_smoothed)) +
  geom_tile(colour = "white") +
  geom_text(aes(label = sprintf("%.2f", p_smoothed),
                colour = p_smoothed > .55), size = 3.5) +
  scale_colour_manual(values = c("FALSE" = "black", "TRUE" = "white"),
                      guide = "none") +
  scale_fill_gradient(low = "white", high = "#234B70", limits = c(0, 1)) +
  coord_equal() +
  labs(x = "Destination state", y = "Origin state", fill = "Probability",
       caption = NULL) +
  theme_apa

stage("13 | Theoretical event constraints")

theoretical <- tibble(n_papers = seq_len(max(constraints$n_papers)),
                      n_events = max_events(n_papers))

fig2 <- ggplot(constraints, aes(n_papers, n_events)) +
  geom_count(colour = "#234B70", alpha = .65) +
  scale_y_continuous(breaks = seq.int(0, max(theoretical$n_events))) +
  geom_step(data = theoretical, linetype = "dashed") +
  scale_size_continuous(range = c(2, 10), trans = "log10") +
  labs(x = "Within-corpus publications", y = "Number of events",
       size = "Authors", caption = NULL) +
  theme_apa

# 14. Simulation study
if(RUN_SIMULATION) {
  stage("14 | Simulation: lexical histories")
  settings <- bind_rows(lapply(SIM_N,function(n) {
    z <- tibble(n=n,scenario="stationary",direction="none",strength=0)
    if(n<2L)return(z)
    bind_rows(z,as_tibble(expand.grid(n=n,scenario=c("isolated","persistent"),
                                      direction=c("toward","away"),strength=SIM_STRENGTH,stringsAsFactors=FALSE)))
  })) %>% mutate(condition=row_number(),.before=1)
  base_ids <- which(lengths(groups)>=5L); stopifnot(length(base_ids)>0L)
  draw_profile <- function(p0,direction,strength) {
    if(direction=="none")return(list(p=p0,target=0,ceiling=0))
    endpoint <- numeric(V); endpoint[which.max(p0/global_probs)] <- 1
    ceiling <- min(jsd(p0,global_probs),jsd(p0,endpoint)); target <- strength*ceiling
    dest <- if(direction=="toward")global_probs else endpoint
    if(target<=1e-14)return(list(p=p0,target=target,ceiling=ceiling))
    f <- function(w)jsd(p0,(1-w)*p0+w*dest)-target
    w <- uniroot(f,c(0,1),tol=1e-10)$root
    p <- (1-w)*p0+w*dest
    stopifnot(abs(sum(p)-1)<1e-9,abs(jsd(p0,p)-target)<1e-7)
    list(p=p,target=target,ceiling=ceiling)
  }
  simulate_history <- function(cfg,r) {
    n <- cfg$n; scenario <- cfg$scenario; direction <- cfg$direction; strength <- cfg$strength
    set.seed(810000L+1000L*match(n,SIM_N)+r)
    candidates <- which(lengths(groups)==n); exact_template <- length(candidates)>0L
    if(!exact_template)candidates <- which(lengths(groups)>=n)
    blank <- tibble(condition=cfg$condition,n=n,scenario=scenario,direction=direction,
                    strength=strength,replicate=r)
    if(!length(candidates))return(mutate(blank,status="no_template"))
    ii <- groups[[candidates[sample.int(length(candidates),1L)]]]
    if(length(ii)>n)ii <- ii[seq.int(sample.int(length(ii)-n+1L,1L),length.out=n)]
    yr <- paper_scores$year[ii]; L <- as.integer(paper_scores$doc_terms[ii])
    b <- as.numeric(A[base_ids[sample.int(length(base_ids),1L)],])
    p0 <- .8*(b+alpha)/(sum(b)+V*alpha)+.2*global_probs
    sh <- draw_profile(p0,direction,strength); p1 <- sh$p
    truth <- rep(FALSE,n); true_cut <- NA_integer_; true_cut_eligible <- FALSE
    if(scenario=="isolated")truth[ceiling(n/2)] <- TRUE
    if(scenario=="persistent") {
      cuts <- if(n>=2L*MIN_SEGMENT)seq.int(MIN_SEGMENT,n-MIN_SEGMENT) else integer()
      cuts <- cuts[yr[cuts]<yr[cuts+1L]]
      true_cut_eligible <- length(cuts)>0L
      true_cut <- if(length(cuts))cuts[which.min(abs(cuts-n/2))] else floor(n/2)
      truth[seq.int(true_cut+1L,n)] <- TRUE
    }
    set.seed(910000L+1000L*cfg$condition+r)
    Y <- t(vapply(seq_len(n),function(j)as.numeric(rmultinom(1L,L[j],if(truth[j])p1 else p0)),numeric(V)))
    ss <- lr_score(Y,colSums(Y)); sy <- lr_score(Y,colSums(Y),log(sym_probs))
    ranks <- list(primary=flag_events(ss),per_term=flag_events(ss/L),
                  symmetric=flag_events(sy),symmetric_per_term=flag_events(sy/L))
    if(n>1L)ranks$LOO <- flag_events(vapply(seq_len(n),function(j)
      lr_score(Y[j,,drop=FALSE],colSums(Y)-Y[j,]),numeric(1))) else ranks$LOO <- 0L
    shift <- shift_test(Y,yr,B=SIM_PERM,detection_only=TRUE)
    shift_rej <- if(shift$method %in% c("structurally_nonrejectable","MC_decision_nonreject"))FALSE else shift$p_shift<=TEST_ALPHA
    if(scenario!="persistent")true_cut_eligible <- NA
    m <- sum(ranks$primary); timing_possible <- n_distinct(yr)>=5L && m>0L && m<n
    timing_bound <- if(timing_possible)exp(-lchoose(n,m)) else NA_real_
    timing_rej <- NA; timing_method <- "not_evaluable"
    if(timing_possible) {
      if(timing_bound>TEST_ALPHA) {timing_rej <- FALSE;timing_method <- "structurally_nonrejectable"}
      else {tt <- timing_test(yr,ranks$primary,B=SIM_PERM,reuse=TRUE);timing_rej <- tt$p_perm<=TEST_ALPHA;timing_method <- tt$method}
    }
    fixed <- mutate(blank,status="ok",exact_template=exact_template,
                    observed_years=n_distinct(yr),true_jsd=jsd(p0,p1),target_jsd=sh$target,
                    common_jsd_ceiling=sh$ceiling,field_distance_delta=jsd(p1,global_probs)-jsd(p0,global_probs),
                    true_cut=true_cut,true_cut_eligible=true_cut_eligible,estimated_cut=shift$cut,
                    shift_method=shift$method,shift_detected=shift_rej,timing_method=timing_method,timing_reject=timing_rej,
                    cut_error=if(isTRUE(shift_rej)&&isTRUE(true_cut_eligible))abs(shift$cut-true_cut)else NA_real_,
                    cut_exact=if(isTRUE(shift_rej)&&isTRUE(true_cut_eligible))shift$cut==true_cut else NA)
    bind_rows(lapply(names(ranks),function(nm) {
      z <- ranks[[nm]]
      mutate(fixed,specification=nm,rank_any=any(z==1L),
             rank_hit=if(any(truth))any(z[truth]==1L)else NA,
             rank_recall=if(any(truth))mean(z[truth])else NA_real_,
             rank_false_positive=if(any(!truth))mean(z[!truth])else NA_real_)
    }))
  }
  sim_all <- vector("list",nrow(settings))
  for(s in seq_len(nrow(settings))) {
    cfg <- settings[s,]; stage(paste("14 | Lexical simulation condition",s,"/",nrow(settings)))
    batches <- split(seq_len(SIM_REPS),ceiling(seq_len(SIM_REPS)/SIM_BATCH))
    sim_all[[s]] <- bind_rows(lapply(seq_along(batches),function(j)
      cached(paste0("sim_lexical_",s,"_",j),function()
        bind_rows(lapply(batches[[j]],function(r)simulate_history(cfg,r))))))
  }
  sim <- bind_rows(sim_all)
  metrics <- c("rank_any","rank_hit","rank_recall","rank_false_positive","shift_detected","timing_reject","cut_error","cut_exact")
  long <- sim %>% filter(status=="ok") %>% mutate(across(all_of(metrics),as.numeric)) %>%
    pivot_longer(all_of(metrics),names_to="metric",values_to="value") %>%
    filter(specification=="primary" | grepl("^rank_",metric))
  sim_summary <- long %>% group_by(condition,n,scenario,direction,strength,specification,metric) %>%
    summarise(n_successful=n(),n_evaluable=sum(is.finite(value)),estimate=safe_mean(value),
              mcse=if(n_evaluable>1L)sd(value,na.rm=TRUE)/sqrt(n_evaluable)else NA_real_,
              n_requested=SIM_REPS,fraction_evaluable=n_evaluable/n_requested,
              per_requested=if(first(metric)%in%c("rank_any","rank_hit","shift_detected","timing_reject"))
                sum(value,na.rm=TRUE)/n_requested else NA_real_,
              mean_true_jsd=mean(true_jsd),mean_field_distance_delta=mean(field_distance_delta),.groups="drop")
  record(sim %>% filter(status=="ok",specification=="primary") %>%
           dplyr::count(condition,shift_method,timing_method,true_cut_eligible),"simulation_evaluability")
  
  # Known timing alternatives: preserve all publication dates and within-author event counts.
  # Gamma=0 gives uniform allocation, positive gamma preferentially selects early slots.
  stage("14 | Simulation: known aggregate timing alternatives")
  timing_template <- paper_scores %>% group_by(author_id) %>%
    filter(n()>=min(FAVORABLE_KS)) %>% mutate(elapsed=year-min(year)) %>% ungroup()
  tg <- split(seq_len(nrow(timing_template)),timing_template$author_id)
  tg <- tg[vapply(tg,function(ii)sum(timing_template$event[ii])>0L,logical(1))]
  tm <- vapply(tg,function(ii)as.integer(sum(timing_template$event[ii])),integer(1))
  tg_grid <- seq.int(0,max(timing_template$elapsed)); tg_total <- sum(tm)
  tg_slots <- match(timing_template$elapsed,tg_grid)
  tg_expect <- numeric(length(tg_grid))
  for(j in seq_along(tg))tg_expect <- tg_expect+tabulate(tg_slots[tg[[j]]],nbins=length(tg_grid))*tm[j]/length(tg[[j]])
  tg_expect <- cumsum(tg_expect)/tg_total
  tg_stat <- function(gamma) {
    sel <- unlist(lapply(seq_along(tg),function(j) {
      ii <- tg[[j]]; ii[sample.int(length(ii),tm[j],prob=exp(-gamma*timing_template$elapsed[ii]))]
    }),use.names=FALSE)
    max(abs(cumsum(tabulate(tg_slots[sel],nbins=length(tg_grid)))/tg_total-tg_expect))
  }
  set.seed(813); tg_null <- replicate(CURVE_REPS,tg_stat(0))
  stime <- bind_rows(lapply(c(0,.1,.3),function(gamma) {
    set.seed(814L+as.integer(gamma*1000)); D <- replicate(SIM_REPS,tg_stat(gamma))
    p <- vapply(D,function(x)mc_p(x,tg_null),numeric(1))
    tibble(gamma=gamma,replicate=seq_len(SIM_REPS),D=D,p_value=p,reject=p<=TEST_ALPHA,
           n_authors=length(tg),n_events=tg_total)
  }))
  record(stime %>% group_by(gamma) %>% summarise(n=n(),rejection_rate=mean(reject),
                                                 mcse=sd(as.numeric(reject))/sqrt(n()),.groups="drop"),"simulation_timing_performance")
  
  # Markov recovery conditional on known states; isolates transition estimation from GMM error.
  stage("14 | Simulation: known Markov states")
  S <- main_m$S; ksim <- K; B <- SIM_PERM
  pi0 <- tabulate(S$z$state,nbins=ksim)+1; pi0 <- pi0/sum(pi0)
  set.seed(992); perm_a <- make_markov_perms(S,B,FALSE);perm_f <- make_markov_perms(S,B,TRUE)
  sim_markov_one <- function(r,rho) {
    set.seed(1200000L+as.integer(10000*rho)+r)
    z <- sample.int(ksim,nrow(S$z),replace=TRUE,prob=pi0)
    for(j in seq_len(max(S$len)-1L)) {
      idx <- S$starts[S$len>j]+j; stay <- runif(length(idx))<rho
      z[idx[stay]] <- z[idx[stay]-1L]
    }
    est <- markov_model(trans_counts(z,S,ksim)); truth <- rho*diag(ksim)+(1-rho)*matrix(pi0,ksim,ksim,byrow=TRUE)
    bind_rows(lapply(c("all_positions","fixed_first"),function(nm) {
      pp <- if(nm=="fixed_first")perm_f else perm_a
      nul <- vapply(seq_len(B),function(j) {
        C <- trans_counts(z[pp[,j]],S,ksim)
        max((diag(C)+alpha)/(rowSums(C)+ksim*alpha))
      },numeric(1))
      obs <- max(diag(est$P)); pv <- mc_p(obs,nul)
      tibble(rho=rho,replicate=r,condition=nm,p_value=pv,reject=pv<=TEST_ALPHA,
             observed_max=obs,true_max=max(diag(truth)),max_bias=obs-max(diag(truth)),
             transition_RMSE=sqrt(mean((est$P-truth)^2)),stationary_RMSE=sqrt(mean((est$pi-pi0)^2)))
    }))
  }
  sm <- list()
  for(rho in c(0,.25,.5)) {
    stage(paste("14 | Known-state persistence rho =",rho))
    batches <- split(seq_len(SIM_MARKOV_REPS),ceiling(seq_len(SIM_MARKOV_REPS)/SIM_BATCH))
    sm[[as.character(rho)]] <- bind_rows(lapply(seq_along(batches),function(j)
      cached(paste0("sim_markov_",as.integer(rho*100),"_",j),function()
        bind_rows(lapply(batches[[j]],function(r)sim_markov_one(r,rho))))))
  }
  record(bind_rows(sm) %>% group_by(rho,condition) %>% summarise(n=n(),
                                                                 rejection_rate=mean(reject),mcse=sd(as.numeric(reject))/sqrt(n()),
                                                                 mean_max_bias=mean(max_bias),mean_transition_RMSE=mean(transition_RMSE),
                                                                 mean_stationary_RMSE=mean(stationary_RMSE),.groups="drop"),"simulation_markov_performance")
  rm(perm_a,perm_f)
  stage("14 | Simulation: end-to-end lexical and state recovery")
  e2e_one <- function(r,rho) {
    set.seed(1510000L+as.integer(10000*rho)+r)
    eligible <- which(lengths(groups)>=2L)
    template <- sample(eligible,SIM_E2E_AUTHORS,replace=TRUE)
    ll <- lapply(template,function(j)groups[[j]])
    lens <- lengths(ll); idx <- unlist(ll,use.names=FALSE)
    aa <- rep(seq_along(ll),lens); yy <- paper_scores$year[idx]; lengths_doc <- paper_scores$doc_terms[idx]
    # Two common lexical distributions sampled from different empirical author profiles.
    tp <- sample(base_ids,2L,replace=FALSE)
    topic <- lapply(tp,function(j) {
      b <- as.numeric(A[j,]); (b+alpha)/(sum(b)+V*alpha)
    })
    Y <- matrix(0,nrow=length(idx),ncol=V); truth <- integer(length(idx)); event <- integer(length(idx))
    gg <- split(seq_along(idx),aa)
    for(ii in gg) {
      b <- as.numeric(A[base_ids[sample.int(length(base_ids),1L)],])
      pa <- (b+alpha)/(sum(b)+V*alpha)
      z <- sample.int(2L,length(ii),replace=TRUE)
      for(j in seq.int(2L,length(ii)))if(runif(1)<rho)z[j] <- z[j-1L]
      truth[ii] <- z
      for(j in seq_along(ii)) {
        pr <- .4*pa+.6*topic[[z[j]]]
        Y[ii[j],] <- as.numeric(rmultinom(1L,lengths_doc[ii[j]],pr))
      }
      event[ii] <- flag_events(lr_score(Y[ii,,drop=FALSE],colSums(Y[ii,,drop=FALSE])))
    }
    keep <- unlist(lapply(gg,function(ii) {
      e <- which(event[ii]==1L); if(!length(e))return(integer())
      ii[seq.int(e[1],length(ii))]
    }),use.names=FALSE)
    out <- tibble(rho=rho,replicate=r,n_generated=length(idx),n_post=length(keep),
                  topic_jsd=jsd(topic[[1]],topic[[2]]),true_max=.5+.5*rho)
    if(length(keep)<MIN_POSTEVENT_DOC)return(mutate(out,status="insufficient_post"))
    Z <- methods::as(Matrix::Matrix(Y[keep,,drop=FALSE],sparse=TRUE),"dgCMatrix")
    colnames(Z) <- keyword_cols;rownames(Z) <- paste0("doc",keep)
    dd <- quanteda::as.dfm(Z);tf <- dfm_weight(dd,scheme="logcount")
    bin <- dd;bin@x[bin@x>0] <- 1
    tfidf <- methods::as(tf,"dgCMatrix") %*% Matrix::Diagonal(x=as.numeric(log(nrow(dd)/pmax(Matrix::colSums(bin),1))))
    sv <- irlba::irlba(tfidf,nv=SVD_DIM,work=min(150L,min(dim(tfidf))),maxit=1000)
    red <- sv$u %*% diag(sv$d,nrow=SVD_DIM)
    bic <- mclust::mclustBIC(red,G=GMM_G_RANGE,verbose=FALSE)
    fit <- mclust::Mclust(red,x=bic,verbose=FALSE)
    if(is.null(fit$classification)||anyNA(fit$classification))return(mutate(out,status="GMM_failed"))
    # Use synthetic, unique UTs; lexicographic tie breaker follows generated row order.
    post <- tibble(author_id=sprintf("a%04d",aa[keep]),year=yy[keep],
                   paper_id=sprintf("d%08d",keep),state=as.integer(fit$classification),true_state=truth[keep])
    Sfit <- make_sequences(post);Strue <- make_sequences(mutate(post,state=true_state))
    eval_seq <- function(S,k) {
      if(length(S$g)<MARKOV_MIN_AUTH)return(c(obs=NA_real_,p=NA_real_))
      st <- S$z$state
      metric <- function(z) {C <- trans_counts(z,S,k);max((diag(C)+alpha)/(rowSums(C)+k*alpha))}
      obs <- metric(st); pp <- make_markov_perms(S,SIM_PERM,TRUE)
      nul <- vapply(seq_len(SIM_PERM),function(j)metric(st[pp[,j]]),numeric(1))
      c(obs=obs,p=mc_p(obs,nul))
    }
    set.seed(1610000L+r);a <- eval_seq(Sfit,fit$G)
    set.seed(1610000L+r);b <- eval_seq(Strue,2L)
    mutate(out,status="ok",G=fit$G,ARI=mclust::adjustedRandIndex(fit$classification,truth[keep]),
           n_sequences=length(Sfit$g),n_transitions=length(Sfit$from),
           fitted_max=unname(a["obs"]),known_state_selected_max=unname(b["obs"]),
           p_fitted=unname(a["p"]),p_known_selected=unname(b["p"]))
  }
  e2e <- list()
  for(rho in c(0,.5)) {
    stage(paste("14 | End-to-end rho =",rho))
    batches <- split(seq_len(SIM_E2E_REPS),ceiling(seq_len(SIM_E2E_REPS)/SIM_BATCH))
    e2e[[as.character(rho)]] <- bind_rows(lapply(seq_along(batches),function(j)
      cached(paste0("sim_e2e_",as.integer(rho*100),"_",j),function()
        bind_rows(lapply(batches[[j]],function(r)tryCatch(e2e_one(r,rho),error=function(e)
          tibble(rho=rho,replicate=r,status="error",error=conditionMessage(e))))))))
  }
  e2e <- bind_rows(e2e)
  if(any(e2e$status=="ok"))record(e2e %>% filter(status=="ok") %>% group_by(rho) %>%
                                    summarise(n_successful=n(),n_requested=SIM_E2E_REPS,mean_ARI=mean(ARI),
                                              MCSE_ARI=sd(ARI)/sqrt(n()),n_p_fitted=sum(is.finite(p_fitted)),
                                              fitted_rejection_rate=safe_mean(p_fitted<=TEST_ALPHA),
                                              MCSE_fitted_reject=if(n_p_fitted>1L)sd(as.numeric(p_fitted<=TEST_ALPHA),na.rm=TRUE)/sqrt(n_p_fitted)else NA_real_,
                                              n_p_known=sum(is.finite(p_known_selected)),known_selected_rejection_rate=safe_mean(p_known_selected<=TEST_ALPHA),
                                              MCSE_known_reject=if(n_p_known>1L)sd(as.numeric(p_known_selected<=TEST_ALPHA),na.rm=TRUE)/sqrt(n_p_known)else NA_real_,
                                              mean_G=mean(G),mean_topic_jsd=mean(topic_jsd),.groups="drop"),"simulation_end_to_end_performance")
  stage("14 | Simulation completed")
}

# 15. Manuscript tables and figures

stage("15 | Manuscript export")

spec_names <- c(primary = "Primary", per_term = "Length-normalised",
                symmetric = "Cumulative-count field",
                symmetric_per_term = "Cumulative-count field + length normalisation",
                LOO = "Leave-one-out", ridge = "Ridge-penalised",
                expanded = "Expanded GMM", identity_screened = "Attribution-screened",
                document_disjoint = "Document-disjoint", strict_later_year = "Strict later-year")
ref_names <- c(all_positions = "Unrestricted", fixed_first = "Fixed first",
               cross_year = "Cross-year", fixed_first_cross_year = "Fixed first + cross-year")
stat_names <- c(max_stationary_mass = "Tπ", max_self_transition = "TP")
score_order <- names(labels)
time_order <- c(score_order, "ridge", "identity_screened", "document_disjoint")
markov_order <- c(score_order, "expanded", "identity_screened", "document_disjoint", "strict_later_year")
score_headers <- c("Primary", "Length-normalised", "Cumulative-count field",
                   "Cumulative-count + length", "Leave-one-out")
baseline_names <- c(LOO = "Leave-one-out", prior_years = "Prior-year", pre_event = "Fixed pre-event")
label <- function(x, dictionary) unname(dictionary[as.character(x)])
min_finite <- function(x) if (any(is.finite(x))) min(x[is.finite(x)]) else NA_real_
fmt <- function(x, digits = 3L) {
  z <- rep("—", length(x))
  ok <- is.finite(x)
  z[ok] <- sprintf(paste0("%.", digits, "f"), x[ok])
  sub("^(-?)0\\.", "\\1.", z)
}
metric_cell <- function(estimate, mcse, n_evaluable = NULL) {
  z <- ifelse(is.finite(estimate), paste0(fmt(estimate, 4L), " (", fmt(mcse, 4L), ")"), "—")
  if (!is.null(n_evaluable)) z <- paste0(z, " [", n_evaluable, "]")
  z
}

# Table 1
bands <- c("1", "2–4", "5–9", "10–21", "≥ 22")
t1 <- events_by_author %>%
  mutate(band = cut(n_papers, breaks = c(0, 1, 4, 9, 21, Inf), labels = bands)) %>%
  group_by(band, .drop = FALSE) %>%
  summarise(n_authors = n(), total_events = sum(n_events),
            max_events = if (n()) max(n_events) else NA_integer_, .groups = "drop") %>%
  transmute(`Publications per author` = as.character(band), `Nominal authors` = n_authors,
            `% of authors` = 100 * n_authors / nrow(events_by_author),
            `Total events` = total_events, `Maximum events per author` = max_events)
t1 <- bind_rows(t1, tibble(`Publications per author` = "Total", `Nominal authors` = nrow(events_by_author),
                           `% of authors` = 100, `Total events` = sum(events_by_author$n_events),
                           `Maximum events per author` = max(events_by_author$n_events)))

# Table 2
sdt_summary <- report("SDT_sensitivity_summary")
t2 <- sdt_summary %>% left_join(length_checks, by = "specification", suffix = c("", "_length")) %>%
  arrange(match(specification, score_order)) %>%
  transmute(Specification = label(specification, spec_names), `Shared events` = shared,
            `Pooled Jaccard` = pooled_jaccard, `Exact agreement` = exact_agreement,
            `Mean within-author score correlation` = mean_rho,
            `Mean within-author length correlation` = mean_within_author_rho)

# Table 3 and Table S6
poisson_sets <- setNames(lapply(all_specs, function(nm) report(paste0("poisson_", nm))), all_specs)
poisson_sets$ridge <- poisson_ridge
poisson_report <- bind_rows(lapply(time_order, function(nm) {
  d <- poisson_sets[[nm]]
  tibble(specification = nm, eligible = nrow(d), calibrated = sum(is.finite(d$p_perm)),
         structural = sum(d$p_lower_bound > TEST_ALPHA, na.rm = TRUE),
         raw_reject = sum(d$p_perm <= TEST_ALPHA, na.rm = TRUE),
         fdr_reject = sum(d$p_perm_fdr <= TEST_ALPHA, na.rm = TRUE),
         min_asymptotic = min_finite(d$p_value), min_conditional = min_finite(d$p_perm),
         min_fdr = min_finite(d$p_perm_fdr))
}))
curve_report <- bind_rows(lapply(all_specs, function(nm)
  mutate(curve_results[[nm]]$summary, specification = nm, .before = 1)))
t3 <- poisson_report %>% left_join(curve_report, by = "specification") %>%
  transmute(Specification = ifelse(specification == "ridge", "Ridge-penalised Poisson", label(specification, spec_names)),
            `Individual tests eligible` = eligible, `Individual tests calibrated` = calibrated,
            `Individual rejections` = raw_reject, `Aggregate histories` = n_authors,
            `Maximum cumulative discrepancy` = statistic, `Aggregate p` = p_global)

# Table 4 and Table S10
markov_report <- bind_rows(lapply(markov_order, function(nm)
  mutate(markov_results[[nm]]$tests$summary, specification = nm, .before = 1))) %>%
  arrange(match(specification, markov_order), match(condition, names(ref_names)), match(stat, names(stat_names)))
t4 <- markov_report %>% filter(specification == "primary") %>%
  transmute(`Reference condition` = label(condition, ref_names), Statistic = label(stat, stat_names),
            Observed = observed, `Null M` = null_mean, `Null SD` = null_sd, Excess = excess,
            Exceedances = n_ge, p = p_empirical)

# Table 5
sim_primary <- sim_summary %>% filter(specification == "primary")
lookup_sim <- function(papers, scen, dir, strength_value, metric_name) {
  d <- sim_primary %>% filter(n == papers, scenario == scen, direction == dir,
                              abs(strength - strength_value) < 1e-10, metric == metric_name)
  if (nrow(d)) d$estimate[1] else NA_real_
}
t5 <- bind_rows(lapply(SIM_N, function(k) tibble(
  Publications = k, `Random-selection reference` = max_events(k) / k,
  `Isolated: towards field` = lookup_sim(k, "isolated", "toward", max(SIM_STRENGTH), "rank_hit"),
  `Isolated: away from field` = lookup_sim(k, "isolated", "away", max(SIM_STRENGTH), "rank_hit"),
  `JSD: stationary` = lookup_sim(k, "stationary", "none", 0, "shift_detected"),
  `JSD: persistent towards` = lookup_sim(k, "persistent", "toward", max(SIM_STRENGTH), "shift_detected"),
  `JSD: persistent away` = lookup_sim(k, "persistent", "away", max(SIM_STRENGTH), "shift_detected"))))

# Table 6, Table S13 and Table S14
sim_timing <- report("simulation_timing_performance")
sim_markov <- report("simulation_markov_performance") %>%
  arrange(rho, match(condition, names(ref_names)))
sim_e2e <- report("simulation_end_to_end_performance") %>% arrange(rho)
e2e_rejection <- bind_rows(lapply(seq_len(nrow(sim_e2e)), function(i) {
  d <- sim_e2e[i, ]
  tibble(rho = d$rho, state = c("Known states", "Estimated states"),
         evaluable = c(d$n_p_known, d$n_p_fitted),
         rate = c(d$known_selected_rejection_rate, d$fitted_rejection_rate),
         mcse = c(d$MCSE_known_reject, d$MCSE_fitted_reject))
})) %>% mutate(rejections = as.integer(round(evaluable * rate)))
t6 <- bind_rows(
  sim_timing %>% transmute(Experiment = "Aggregate timing", Parameter = paste0("γT = ", fmt(gamma, 2L)),
                           Diagnostic = "Cumulative discrepancy", Rejections = paste0(round(n * rejection_rate), "/", n),
                           `Rejection frequency` = rejection_rate, MCSE = mcse),
  sim_markov %>% transmute(Experiment = "Known-state Markov", Parameter = paste0("ρ = ", fmt(rho, 2L)),
                           Diagnostic = label(condition, ref_names), Rejections = paste0(round(n * rejection_rate), "/", n),
                           `Rejection frequency` = rejection_rate, MCSE = mcse),
  e2e_rejection %>% transmute(Experiment = "End-to-end", Parameter = paste0("ρ = ", fmt(rho, 2L)),
                              Diagnostic = state, Rejections = paste0(rejections, "/", evaluable),
                              `Rejection frequency` = rate, MCSE = mcse))

# Table S1
s1 <- table_event_constraints %>% arrange(n_papers) %>%
  transmute(Publications = n_papers, `Nominal authors` = n_authors,
            `% of authors` = 100 * n_authors / nrow(events_by_author), `Total events` = total_events,
            `Theoretical maximum` = theoretical_max, `Observed minimum` = observed_min,
            `Observed maximum` = observed_max, `% at maximum` = pct_at_max)

# Table S2
s2a <- tibble(Indicator = c("Nominal authors", "Author–document links", "Discarded name fragments",
                            "Records with discarded fragments", "Histories affected by discarded fragments",
                            "Matched author–document–ORCID records", "Unique ORCID identifiers matched",
                            "Nominal histories with an ORCID match", "Nominal identifiers with conflicting ORCIDs",
                            "ORCIDs linked to multiple nominal names", "Histories flagged for ORCID-linked name variants",
                            "Histories flagged by any attribution indicator"),
              Count = c(n_distinct(df_long$author_id), nrow(df_long), sum(!fragments$valid), length(flagged),
                        sum(identity_audit$affected_AF), nrow(matches), n_distinct(matches$orcid),
                        sum(identity_audit$ORCID_matched), length(conflict_names),
                        nrow(matches %>% group_by(orcid) %>% summarise(n_names = n_distinct(author_id), .groups = "drop") %>% filter(n_names > 1L)),
                        length(variant_names), sum(identity_audit$flagged_identity)))
s2b <- identity_audit %>% group_by(flagged_identity) %>%
  summarise(n_authors = n(), n_links = sum(n_papers), n_ge4 = sum(n_papers >= 4L),
            n_ge5 = sum(n_papers >= 5L), .groups = "drop") %>%
  transmute(`Attribution status` = ifelse(flagged_identity, "Flagged", "Not flagged"),
            `Nominal authors` = n_authors, `Author–document links` = n_links,
            `Histories ≥ 4 papers` = n_ge4, `Histories ≥ 5 papers` = n_ge5)

# Table S3
s3a <- thresholds %>% transmute(Quantile = tau, `% with event` = Pct_with_event,
                                `Mean events` = Mean_events, `Observed total` = Total_events,
                                `Theoretical total` = Theoretical_total)
s3b <- appendix_Favorable %>% transmute(Subset = paste0("≥ ", FAVORABLE_KS, " papers"), Histories = n_authors,
                                        `% with event` = pct_with_event, `Maximum events` = max_events,
                                        `Poisson eligible` = poisson_n_tested, `Minimum asymptotic p` = poisson_min_p,
                                        `Minimum exact p` = poisson_min_perm_p)

# Table S4
pre_summary <- pre_overlap %>% summarise(baseline = "pre_event", n_authors = n(),
                                         mean_jaccard = safe_mean(jaccard), exact_agreement = mean(exact_agreement),
                                         expected_exact = mean(expected_exact), observed_overlap = sum(intersection),
                                         expected_overlap = sum(expected_overlap), mean_within_author_rho = NA_real_)
s4a <- bind_rows(table_baseline_overlap, pre_summary) %>%
  arrange(match(baseline, names(baseline_names))) %>%
  transmute(Baseline = label(baseline, baseline_names), Histories = n_authors,
            `Mean Jaccard` = mean_jaccard, `Exact agreement` = exact_agreement, `Expected exact` = expected_exact,
            `Observed overlap` = observed_overlap, `Expected overlap` = expected_overlap,
            `Mean score correlation` = mean_within_author_rho)
pre_corr <- report("appendix_pre_event_baseline")
s4b <- tibble(Comparison = c("Leave-one-out (sample)", "Leave-one-out (excluding singleton uniform reference)",
                             "Fixed pre-event (event observations)"),
              Observations = c(appendix_LOO$n_sample, appendix_LOO$n_sample - appendix_LOO$n_singleton_uniform_reference,
                               pre_corr$n_event_papers_compared),
              `Spearman correlation` = c(appendix_LOO$spearman_rho, appendix_LOO$spearman_rho_non_singleton, pre_corr$spearman_rho))
s4c <- bind_rows(lapply(c("identity_screened", "document_disjoint"), function(nm)
  mutate(report(paste0("baseline_overlap_", nm)), subset = nm, .before = 1))) %>%
  arrange(match(subset, names(spec_names)), match(baseline, names(baseline_names))) %>%
  transmute(Subset = label(subset, spec_names), Baseline = label(baseline, baseline_names), Histories = n_authors,
            `Mean Jaccard` = mean_jaccard, `Exact agreement` = exact_agreement, `Expected exact` = expected_exact)
s4d <- report("SDT_sensitivity_by_density") %>%
  mutate(value = paste(fmt(exact_agreement), fmt(expected_exact), fmt(mean_jaccard), sep = " / ")) %>%
  select(n_papers, n_authors, specification, value) %>%
  pivot_wider(names_from = specification, values_from = value) %>% arrange(n_papers) %>%
  select(n_papers, n_authors, all_of(score_order))
names(s4d) <- c("Publications", "Histories", score_headers)

# Table S5
s5 <- length_checks %>% arrange(match(specification, score_order)) %>%
  transmute(Specification = label(specification, spec_names), `Finite scores` = n_finite,
            `Positive scores` = n_positive, `Pooled ρ` = rho_all, `Pooled ρ (non-singleton)` = rho_non_singleton,
            `Mean within-author ρ` = mean_within_author_rho, `Events at shortest length` = events_at_min_length,
            `% at shortest length` = 100 * events_at_min_length / n_events,
            `Mean event length` = event_mean_length, `Mean non-event length` = non_event_mean_length)

# Table S6
s6a <- poisson_report %>% transmute(Specification = label(specification, spec_names), Eligible = eligible,
                                    Calibrated = calibrated, `Structurally non-rejectable` = structural,
                                    `Raw rejections` = raw_reject, `FDR rejections` = fdr_reject,
                                    `Min. asymptotic p` = min_asymptotic, `Min. conditional p` = min_conditional,
                                    `Min. FDR p` = min_fdr)
s6b <- curve_report %>% transmute(Specification = label(specification, spec_names), Histories = n_authors,
                                  Observations = n_units, Events = n_events, `Max. |gap|` = statistic,
                                  `Signed gap` = max_signed_gap, `Elapsed year` = gap_year,
                                  `95% critical value` = critical, p = p_global)

# Table S7
s7a <- table_sustained_shifts %>% arrange(n_papers) %>%
  transmute(Publications = n_papers, Histories = n_authors, Evaluable = n_evaluable,
            `Raw rejections` = n_detected, `FDR rejections` = n_detected_fdr)
shift_sets <- list(primary = shift_results, identity_screened = report("sustained_shifts_identity_screened"),
                   document_disjoint = report("sustained_shifts_document_disjoint"))
s7b <- bind_rows(lapply(names(shift_sets), function(nm) {
  d <- shift_sets[[nm]] %>% filter(n_papers >= 2L * MIN_SEGMENT)
  tibble(Subset = label(nm, spec_names), `Histories ≥ 4 papers` = nrow(d),
         Evaluable = sum(is.finite(d$p_shift)), `Structurally non-rejectable` = sum(d$p_lower_bound > TEST_ALPHA, na.rm = TRUE),
         `Raw rejections` = sum(d$p_shift <= TEST_ALPHA, na.rm = TRUE),
         `FDR rejections` = sum(d$p_shift_fdr <= TEST_ALPHA, na.rm = TRUE),
         `Min. p` = min_finite(d$p_shift), `Min. FDR p` = min_finite(d$p_shift_fdr))
}))

# Table S8
s8a <- bind_rows(gmm_summary) %>% arrange(match(specification, c(score_order, "expanded"))) %>%
  transmute(Specification = label(specification, spec_names), Components = G, Model = model, BIC = BIC,
            `Upper boundary` = ifelse(upper_boundary, "Yes", "No"), `Author–document observations` = n_author_documents,
            `Unique publications` = n_unique_documents, `ARI vs. primary` = ARI_vs_primary)
gmm_fits <- c(fits, list(expanded = expanded))
s8b <- bind_rows(lapply(names(gmm_fits), function(nm) {
  g <- gmm_fits[[nm]]
  if (g$status != "ok") return(NULL)
  g$bic_table %>% filter(is.finite(BIC)) %>% group_by(G) %>%
    slice_max(BIC, n = 1L, with_ties = FALSE) %>% ungroup() %>%
    transmute(Components = G, specification = nm, value = paste0(sprintf("%.2f", BIC), " (", model, ")"))
})) %>% pivot_wider(names_from = specification, values_from = value) %>%
  right_join(tibble(Components = GMM_EXT_RANGE), by = "Components") %>% arrange(Components)
for (nm in names(gmm_fits)) if (!nm %in% names(s8b)) s8b[[nm]] <- NA_character_
s8b <- s8b %>% select(Components, all_of(names(gmm_fits)))
names(s8b) <- c("Components", score_headers, "Expanded")

# Table S9
unique_primary <- report("unique_pair_descriptive_primary")
s9a <- main_m$state_table %>% left_join(unique_primary, by = "state", suffix = c("", "_unique")) %>%
  arrange(state) %>% transmute(State = state, `Stationary mass` = stationary_mass, Outgoing = outgoing,
                               `Self count` = self_count, `Raw persistence` = persistence_raw,
                               `Smoothed persistence` = persistence, `Unique outgoing` = outgoing_unique,
                               `Unique self count` = self_count_unique, `Unique smoothed persistence` = persistence_smoothed)
s9b <- bind_rows(lapply(markov_order, function(nm) mutate(markov_results[[nm]]$audit, specification = nm, .before = 1))) %>%
  transmute(Specification = label(specification, spec_names), Histories = n_authors, Transitions = n_transitions,
            `Within year` = within_year, `Cross year` = cross_year, `Length two` = n_length_two,
            `Permutable fixed first` = n_permutable_fixed_first, `Unique pairs` = n_unique_document_pairs,
            `Unique pair-state` = n_unique_pair_state_combinations, `Max. multiplicity` = max_pair_multiplicity)
s9c <- transition_table %>% arrange(from, to) %>%
  transmute(Origin = from, Destination = to, Count = count, `Raw probability` = p_raw,
            `Smoothed probability` = p_smoothed, `Contributing histories` = n_authors, `Unique ordered pairs` = n_unique_pairs)

# Table S10
s10 <- markov_report %>% transmute(Specification = label(specification, spec_names), Reference = label(condition, ref_names),
                                   `Stat.` = label(stat, stat_names), Histories = n_authors, Transitions = n_transitions,
                                   Observed = observed, `Null M` = null_mean, `Null SD` = null_sd,
                                   `Null 95% interval` = paste0(fmt(null_q025), "–", fmt(null_q975)),
                                   Excess = excess, `Exceed.` = n_ge, p = p_empirical)

# Table S11
sim_design <- settings %>% transmute(ID = condition, Papers = n,
                                     Scenario = str_to_sentence(scenario),
                                     Direction = label(direction, c(none = "—", toward = "Towards", away = "Away")),
                                     Strength = strength)
rank_panel <- function(metric_name) {
  z <- sim_summary %>% filter(metric == metric_name) %>%
    transmute(ID = condition, specification, value = metric_cell(estimate, mcse)) %>%
    pivot_wider(names_from = specification, values_from = value)
  z <- sim_design %>% left_join(z, by = "ID") %>% select(all_of(names(sim_design)), all_of(score_order))
  names(z) <- c(names(sim_design), score_headers)
  z
}
s11 <- list(A_Any_event = rank_panel("rank_any"), B_Altered_document_selected = rank_panel("rank_hit"),
            C_Altered_document_recovery = rank_panel("rank_recall"), D_Unaltered_document_selection = rank_panel("rank_false_positive"))

# Table S12
shift_metrics <- c("shift_detected", "timing_reject", "cut_exact", "cut_error")
s12a <- sim_primary %>% filter(metric %in% shift_metrics) %>%
  transmute(ID = condition, metric, value = metric_cell(estimate, mcse, n_evaluable)) %>%
  pivot_wider(names_from = metric, values_from = value) %>%
  right_join(sim_design, by = "ID") %>% arrange(ID) %>% select(all_of(names(sim_design)), all_of(shift_metrics))
names(s12a) <- c(names(sim_design), "JSD rejection", "Poisson rejection", "Exact cut recovery", "Absolute cut error")
sim_eval <- report("simulation_evaluability") %>% group_by(condition) %>%
  summarise(jsd_structural = sum(n[shift_method == "structurally_nonrejectable"]),
            jsd_unevaluable = sum(n[shift_method == "not_evaluable"]),
            poisson_structural = sum(n[timing_method == "structurally_nonrejectable"]),
            poisson_unevaluable = sum(n[timing_method == "not_evaluable"]),
            poisson_failed = sum(n[timing_method == "observed_fit_failed"]), .groups = "drop")
s12b <- sim_primary %>% filter(metric == "rank_any") %>%
  select(condition, mean_true_jsd, mean_field_distance_delta) %>% left_join(sim_eval, by = "condition") %>%
  rename(ID = condition) %>% right_join(sim_design, by = "ID") %>% arrange(ID) %>%
  select(all_of(names(sim_design)), mean_true_jsd, mean_field_distance_delta, jsd_structural,
         jsd_unevaluable, poisson_structural, poisson_unevaluable, poisson_failed)
names(s12b) <- c(names(sim_design), "Mean true JSD", "Mean field-distance change", "JSD structural", "JSD not evaluable",
                 "Poisson structural", "Poisson not evaluable", "Observed Poisson fit failures")

# Table S13
s13 <- sim_markov %>% transmute(ρ = rho, Reference = label(condition, ref_names), Replications = n,
                                `Rejection frequency` = rejection_rate, MCSE = mcse, `Mean max. persistence bias` = mean_max_bias,
                                `Transition RMSE` = mean_transition_RMSE, `Stationary RMSE` = mean_stationary_RMSE)

# Table S14
s14a <- sim_e2e %>% transmute(ρ = rho, Requested = n_requested, Successful = n_successful, `Mean components` = mean_G,
                              `Mean ARI` = mean_ARI, `MCSE of ARI` = MCSE_ARI, `Mean topic JSD` = mean_topic_jsd)
s14b <- e2e_rejection %>% transmute(ρ = rho, `State membership` = state, `Evaluable tests` = evaluable,
                                    Rejections = rejections, `Rejection frequency` = rate, MCSE = mcse)

# Table S15

s15 <- poisson_fits %>%
  filter(is.finite(p_perm)) %>%
  arrange(p_perm_fdr, p_perm, p_value, author_id) %>%
  slice_head(n = 20L) %>%
  transmute(
    `Nominal author ID` = author_id,
    Publications = n_papers,
    Years = n_years,
    Events = n_events,
    `Deviance difference` = dev_diff,
    `Asymptotic p` = p_value,
    `Exact p` = p_perm,
    `FDR-adjusted exact p` = p_perm_fdr
  )

orcid_s15 <- matches %>%
  distinct(author_id, paper_id, orcid) %>%
  group_by(author_id) %>%
  summarise(
    `Recorded ORCID(s)` = paste(
      sort(unique(orcid)), collapse = "; "
    ),
    matched_publications = n_distinct(paper_id),
    .groups = "drop"
  )

s15_original <- s15

s15 <- s15 %>%
  left_join(
    orcid_s15,
    by = c("Nominal author ID" = "author_id")
  ) %>%
  mutate(
    matched_publications = coalesce(
      matched_publications, 0L
    )
  )

stopifnot(
  nrow(s15) == 20L,
  all(s15$matched_publications <= s15$Publications),
  identical(
    select(s15, all_of(names(s15_original))),
    s15_original
  )
)

s15 <- s15 %>%
  mutate(
    `ORCID coverage` = paste0(
      matched_publications, "/", Publications
    )
  ) %>%
  select(-matched_publications) %>%
  relocate(
    `Recorded ORCID(s)`,
    `ORCID coverage`,
    .after = `Nominal author ID`
  )

main_tables <- list(
  Table_01_Publication_Density_and_Observed_Event_Counts = list(Data = t1),
  Table_02_Event_Classification_Agreement_and_Document_Length_Sensitivity_Across_Log_Likelihood_Ratio_Specifications = list(Data = t2),
  Table_03_Individual_Level_and_Aggregate_Temporal_Diagnostics_Across_Analytical_Specifications = list(Data = t3),
  Table_04_Observed_Markov_Statistics_and_Conditional_Permutation_Reference_Distributions = list(Data = t4),
  Table_05_Lexical_Event_Recovery_and_Sustained_Change_Detection_Across_Simulated_Publication_Densities = list(Data = t5),
  Table_06_Temporal_and_Markov_Detection_Performance_Under_Known_Data_Generating_Mechanisms = list(Data = t6))
supplementary_tables <- list(
  Table_S01_Distribution_of_Publication_Histories_by_Document_Count = list(Data = s1),
  Table_S02_Author_Attribution_Audit_and_ORCID_Coverage = list(A_Attribution_indicators = s2a, B_Screening_coverage = s2b),
  Table_S03_Event_Counts_and_Theoretical_Limits_Across_Percentile_Thresholds = list(A_Thresholds = s3a, B_Publication_density_subsets = s3b),
  Table_S04_Baseline_Sensitivity_and_Within_Author_Classification_Agreement = list(A_Conditional_comparisons = s4a, B_Pooled_score_comparisons = s4b, C_Attribution_subsets = s4c, D_Agreement_by_density = s4d),
  Table_S05_Document_Length_and_Smoothing_Sensitivity_Diagnostics = list(Data = s5),
  Table_S06_Individual_and_Aggregate_Temporal_Sensitivity_Analyses = list(A_Individual_Poisson = s6a, B_Aggregate_timing = s6b),
  Table_S07_Sustained_Lexical_Change_and_Permutation_Based_Inference = list(A_Publication_density = s7a, B_Sensitivity_subsets = s7b),
  Table_S08_Gaussian_Mixture_Model_Selection_and_Classification_Sensitivity = list(A_Selected_solutions = s8a, B_Best_BIC_by_components = s8b),
  Table_S09_Transition_Counts_State_Persistence_and_Document_Pair_Multiplicity = list(A_State_summaries = s9a, B_Sequence_and_pair_audit = s9b, C_Complete_transition_counts = s9c),
  Table_S10_Markov_Diagnostics_Across_Specifications_and_Conditional_Null_Models = list(Data = s10),
  Table_S11_Lexical_Event_Recovery_Across_Simulation_Conditions = s11,
  Table_S12_Sustained_Change_and_Individual_Temporal_Simulation_Performance = list(A_Rejection_and_localisation = s12a, B_Perturbation_and_evaluability = s12b),
  Table_S13_Markov_Estimation_Performance_Under_Known_State_Membership = list(Data = s13),
  Table_S14_End_to_End_State_Recovery_and_Persistence_Detection = list(A_State_recovery = s14a, B_Persistence_detection = s14b),
  Table_S15_Individual_Level_Temporal_Diagnostics = list(Data = s15))
figures <- list(
  Figure_01_Empirical_Cumulative_Distribution_of_Publication_History_Lengths = fig1,
  Figure_02_Observed_Event_Counts_and_Theoretical_Upper_Bounds = fig2,
  Figure_03_Observed_and_Conditional_Expected_Cumulative_Event_Distributions = fig3,
  Figure_04_Pooled_Post_Event_State_Transition_Probabilities = fig4)

stopifnot(
  length(main_tables) == 6L,
  length(supplementary_tables) == 15L,
  length(figures) == 4L,
  nrow(s15) == 20L,
  all(vapply(figures, inherits, logical(1), "ggplot")),
  sum(s9c$Count) == main_m$audit$n_transitions,
  sum(t1$`Total events`[t1$`Publications per author` != "Total"]) ==
    sum(events_by_author$n_events)
)

# Write one workbook per numbered table; panels are worksheets.
for (d in c("figures", "tables", "supplementary"))
  dir.create(file.path(OUT, d), recursive = TRUE, showWarnings = FALSE)
expected <- c(file.path("figures", paste0(names(figures), ".pdf")),
              file.path("figures", paste0(names(figures), ".png")),
              file.path("tables", paste0(names(main_tables), ".xlsx")),
              file.path("supplementary", paste0(names(supplementary_tables), ".xlsx")))
existing <- list.files(OUT, recursive = TRUE, all.files = TRUE, no.. = TRUE)
if (length(setdiff(existing, expected)))
  stop("Unexpected files in output directory: ", paste(setdiff(existing, expected), collapse = ", "))
for (nm in names(figures)) {
  ggsave(file.path(OUT, "figures", paste0(nm, ".pdf")), figures[[nm]], width = 8, height = 6)
  ggsave(file.path(OUT, "figures", paste0(nm, ".png")), figures[[nm]], width = 8, height = 6,
         dpi = 600, bg = "white")
}
for (nm in names(main_tables))
  writexl::write_xlsx(main_tables[[nm]], file.path(OUT, "tables", paste0(nm, ".xlsx")))
for (nm in names(supplementary_tables))
  writexl::write_xlsx(supplementary_tables[[nm]], file.path(OUT, "supplementary", paste0(nm, ".xlsx")))
stopifnot(setequal(list.files(OUT, recursive = TRUE, all.files = TRUE, no.. = TRUE), expected))

# Computational reproducibility
saveRDS(
  list(
    signature = signature,
    session_info = sessionInfo(),
    timing_simulation = stime,
    timing_null = tg_null
  ),
  file.path(CACHE, "reproducibility.rds")
)

message("Checkpoints retained: ", CACHE)
message("Output: ", OUT)
