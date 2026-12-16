# =============================================================================
# Reproduces the in-sample tables of
# "Reading the Copom: Word Embeddings, Central Bank Text and Core Inflation
#  Forecasts in Brazil" (Mazuco & Tebaldi):
#
#   Table 3 ("Estimated coefficients: AR and ARX", tab:coeficientes1)  -> 10 PCs
#   Table 4 ("In-sample goodness of fit", tab:ajuste)                  -> 10 PCs
#   Table 8 ("Estimated coefficients: AR and ARX with four principal
#            components", tab:coef-pc4, robustness section)            ->  4 PCs
#
# Run from the repository root:   Rscript code/01_in_sample_tables.R
#
# Input:
#   data/processed/monthly_text_ipca.xlsx  - 314 monthly obs, Feb/2000 - Mar/2026
#       data         : month
#       IPCA_dessaz  : core IPCA (IPCA-EX0, SGS 11427), % m/m  <- used here
#                      (despite the name, this is the core series, not seasonally
#                       adjusted; it matches Table 1: mean 0.449, min -0.27,
#                       max 1.66)
#       IPCA_mm      : headline IPCA, % m/m (NOT used)
#       PC1_std ...  : standardized principal components of the document
#                      embeddings, full sample, carried forward between minutes
#
# Specification (Section 4 of the paper):
#   y_t = 100 * [ prod_{j=1..h} (1 + r_{t+j}) - 1 ]       (accumulated core, %)
#   AR : y_t = a + sum_{j=0..p} b_j r_{t-j}                        + e
#   ARX: y_t = a + sum_{j=0..p} b_j r_{t-j} + sum_{i=1..k} g_i PC_{i,t} + e
#   p = 12 (h = 3, 6), p = 9 (h = 12); contemporaneous PCs only
#   OLS, Newey-West HAC covariance, bandwidth h - 1, Bartlett kernel,
#   no prewhitening, no small-sample adjustment; p-values from N(0,1).
#   The AR model uses the same estimation sample as the ARX.
#
# Output (written to output/):
#   table3_coefficients_pc10.csv, table3_coefficients_long_pc10.csv,
#   table4_goodness_of_fit_pc10.csv  (and the same files with suffix _pc4)
# =============================================================================

suppressPackageStartupMessages({
  library(readxl)    # read_excel
  library(sandwich)  # NeweyWest
})

# ---- Settings ---------------------------------------------------------------
input_file <- file.path("data", "processed", "monthly_text_ipca.xlsx")
output_dir <- "output"
horizons   <- c(3, 6, 12)
p_lags     <- c(`3` = 12, `6` = 12, `12` = 9)
pc_sets    <- c(10, 4)     # 10 = main text (Tables 3-4); 4 = robustness (Table 8)

dir.create(output_dir, showWarnings = FALSE)

# ---- Data -------------------------------------------------------------------
d    <- as.data.frame(read_excel(input_file))
d    <- d[order(d$data), ]
core <- d$IPCA_dessaz                      # core IPCA, % m/m
T_   <- nrow(d)

lag_vec <- function(x, j) c(rep(NA, j), x[seq_len(length(x) - j)])

# Accumulated core inflation over t+1 ... t+h, in %
accum_forward <- function(x_pct, h) {
  r <- x_pct / 100
  y <- rep(NA_real_, length(r))
  for (t in seq_len(length(r) - h)) y[t] <- (prod(1 + r[(t + 1):(t + h)]) - 1) * 100
  y
}

build_data <- function(h, p, k) {
  X <- sapply(0:p, function(j) lag_vec(core, j))
  colnames(X) <- paste0("Core_L", 0:p)
  P <- as.matrix(d[, paste0("PC", 1:k, "_std")])
  colnames(P) <- paste0("PC", 1:k)
  na.omit(data.frame(y = accum_forward(core, h), X, P))
}

# ---- Estimation -------------------------------------------------------------
stars <- function(p) ifelse(p < 0.01, "***", ifelse(p < 0.05, "**", ifelse(p < 0.10, "*", "")))

estimate <- function(formula, df, h) {
  m  <- lm(formula, data = df)
  V  <- NeweyWest(m, lag = h - 1, prewhite = FALSE, adjust = FALSE)
  se <- sqrt(diag(V))
  z  <- coef(m) / se
  pv <- 2 * pnorm(-abs(z))
  n  <- nobs(m); k <- length(coef(m))
  ll <- as.numeric(logLik(m))
  list(
    coef = data.frame(variable = names(coef(m)), coef = coef(m), se = se,
                      p = pv, sig = stars(pv), row.names = NULL),
    fit  = c(R2 = summary(m)$r.squared, R2adj = summary(m)$adj.r.squared,
             # AIC/BIC counting only the regression coefficients (as in the
             # paper / statsmodels); R's AIC() also counts sigma^2.
             AIC = -2 * ll + 2 * k, BIC = -2 * ll + log(n) * k, N = n)
  )
}

fmt <- function(b, s) ifelse(is.na(b), "---", sprintf("%6.3f %-3s", b, s))

run_tables <- function(n_pcs) {
  results <- list()
  for (h in horizons) {
    p   <- p_lags[as.character(h)]
    df  <- build_data(h, p, n_pcs)
    ar_vars <- paste0("Core_L", 0:p)
    f_ar  <- reformulate(ar_vars, "y")
    f_arx <- reformulate(c(ar_vars, paste0("PC", 1:n_pcs)), "y")
    results[[paste0("h", h)]] <- list(AR = estimate(f_ar, df, h), ARX = estimate(f_arx, df, h))
  }

  # ---- Coefficient table ----------------------------------------------------
  all_vars <- c("(Intercept)", paste0("Core_L", 0:12), paste0("PC", 1:n_pcs))
  tab_coef <- data.frame(Variable = sub("\\(Intercept\\)", "Constant", all_vars))
  for (h in horizons) for (mod in c("AR", "ARX")) {
    cf <- results[[paste0("h", h)]][[mod]]$coef
    i  <- match(all_vars, cf$variable)
    tab_coef[[sprintf("h%d_%s", h, mod)]] <- fmt(cf$coef[i], cf$sig[i])
  }
  label <- if (n_pcs == 10) "Table 3" else "Table 8 (robustness)"
  cat(sprintf("\n%s - Estimated coefficients: AR and ARX with %d PCs (NW HAC, bandwidth h-1)\n",
              label, n_pcs))
  cat("*** p<0.01, ** p<0.05, * p<0.10\n\n")
  print(tab_coef, row.names = FALSE, right = FALSE)

  # ---- Goodness of fit ------------------------------------------------------
  tab_fit <- sapply(names(results), function(hn)
    c(AR = results[[hn]]$AR$fit, ARX = results[[hn]]$ARX$fit))
  cat(sprintf("\nIn-sample goodness of fit, ARX with %d PCs%s\n\n", n_pcs,
              if (n_pcs == 10) " (Table 4)" else ""))
  print(round(tab_fit, 3))

  # ---- Export ---------------------------------------------------------------
  long <- do.call(rbind, lapply(names(results), function(hn)
    do.call(rbind, lapply(c("AR", "ARX"), function(mod)
      cbind(horizon = hn, model = mod, results[[hn]][[mod]]$coef)))))
  sfx <- sprintf("_pc%d", n_pcs)
  write.csv(long,     file.path(output_dir, paste0("table3_coefficients_long", sfx, ".csv")), row.names = FALSE)
  write.csv(tab_coef, file.path(output_dir, paste0("table3_coefficients", sfx, ".csv")),      row.names = FALSE)
  write.csv(tab_fit,  file.path(output_dir, paste0("table4_goodness_of_fit", sfx, ".csv")))
}

for (k in pc_sets) run_tables(k)
cat(sprintf("\nSaved CSV files to %s/\n", output_dir))
