# =============================================================================
# Reproduces Table 7 ("Out-of-sample evaluation: Clark and West test, AR versus
# ARX", tab:clarkwest) of "Reading the Copom: Word Embeddings, Central Bank Text
# and Core Inflation Forecasts in Brazil" (Mazuco & Tebaldi).
#
# Run from the repository root:   Rscript code/02_out_of_sample_clark_west.R
#
# Input:
#   data/processed/monthly_text_ipca.xlsx - 314 monthly obs, Feb/2000 - Mar/2026
#     data           : month
#     IPCA_dessaz    : core IPCA (IPCA-EX0, SGS 11427), % m/m  <- used here
#     doc_emb_0..99  : 100-dim Word2Vec (CBOW) embedding of the latest minutes,
#                      carried forward to months without minutes
#
# Procedure, as implemented in the authors' code (verified forecast by forecast
# against Forecasts_Detail in oos_msfe_results.xlsx):
#   * Target: y_t = 100*[prod_{j=1..h}(1 + r_{t+j}) - 1], accumulated core IPCA.
#   * Regressors: core lags 0..p (p = 12 for h = 3, 6; p = 9 for h = 12) and,
#     for ARX, the first k contemporaneous PCs (k = 1, 4, 10).
#   * Expanding window. For each forecast origin t (first: Feb/2010, i.e. the
#     121st month), the model is estimated on rows 1..t-1 and forecasts y_t
#     using row t.
#   * Recursive PCA: at each origin, PCA (covariance, i.e. centered but not
#     scaled) of the monthly doc_emb rows 1..t-1; the loadings are applied to
#     rows 1..t. Sign/scale of the PCs is irrelevant for OLS forecasts, so no
#     standardization is needed.
#   * MSFE ratio = MSFE(ARX) / MSFE(AR).
#   * Clark-West (2007): f_t = e_AR^2 - [e_ARX^2 - (yhat_AR - yhat_ARX)^2];
#     CW = mean(f) / sqrt(LRV/n), LRV = Bartlett (Newey-West) long-run variance
#     with bandwidth h - 1; one-sided p-value from N(0,1).
#
# NOTE on the estimation window (option `realized_only`):
#   With realized_only = FALSE (authors' code, reproduces the paper) the
#   estimation sample at origin t includes rows t-h+1..t-1, whose targets use
#   inflation realized AFTER t. This is a mild look-ahead in the dependent
#   variable. Set realized_only = TRUE to use only rows s <= t - h, whose
#   target is fully observed at t (a strict real-time design).
# =============================================================================

suppressPackageStartupMessages({
  library(readxl)
})

# ---- Settings ---------------------------------------------------------------
input_file    <- file.path("data", "processed", "monthly_text_ipca.xlsx")
output_dir    <- "output"
horizons      <- c(3, 6, 12)
p_lags        <- c(`3` = 12, `6` = 12, `12` = 9)
pc_sets       <- c(1, 4, 10)
first_origin  <- 121          # row of Feb/2010 (120 months before it)
realized_only <- FALSE        # FALSE reproduces the paper; see NOTE above
alpha         <- 0.10

# ---- Data -------------------------------------------------------------------
d    <- as.data.frame(read_excel(input_file))
d    <- d[order(d$data), ]
core <- d$IPCA_dessaz
EMB  <- as.matrix(d[, paste0("doc_emb_", 0:99)])
T_   <- nrow(d)

lag_vec <- function(x, j) c(rep(NA, j), x[seq_len(length(x) - j)])

accum_forward <- function(x_pct, h) {
  r <- x_pct / 100
  y <- rep(NA_real_, length(r))
  for (t in seq_len(length(r) - h)) y[t] <- (prod(1 + r[(t + 1):(t + h)]) - 1) * 100
  y
}

# Recursive PCA: loadings from rows 1..(t-1), scores for rows 1..t
recursive_pcs <- function(t, k) {
  B  <- EMB[1:(t - 1), , drop = FALSE]
  mu <- colMeans(B)
  V  <- svd(sweep(B, 2, mu), nu = 0, nv = k)$v
  sweep(EMB[1:t, , drop = FALSE], 2, mu) %*% V
}

# OLS forecast: fit on rows `train`, predict row t
ols_forecast <- function(y, Z, train, t) {
  ok <- train[complete.cases(Z[train, , drop = FALSE]) & !is.na(y[train])]
  b  <- qr.coef(qr(cbind(1, Z[ok, , drop = FALSE])), y[ok])
  sum(c(1, Z[t, ]) * b)
}

# Newey-West (Bartlett) long-run variance, bandwidth L, divisor n
nw_lrv <- function(x, L) {
  x <- x - mean(x); n <- length(x)
  g <- function(j) sum(x[(j + 1):n] * x[1:(n - j)]) / n
  v <- g(0)
  if (L > 0) for (j in 1:L) v <- v + 2 * (1 - j / (L + 1)) * g(j)
  v
}

clark_west <- function(y, f_ar, f_arx, h) {
  f  <- (y - f_ar)^2 - ((y - f_arx)^2 - (f_ar - f_arx)^2)
  cw <- mean(f) / sqrt(nw_lrv(f, h - 1) / length(f))
  c(CW = cw, p = 1 - pnorm(cw))
}

# ---- Out-of-sample loop -----------------------------------------------------
results  <- list()
forecast_detail <- list()

for (h in horizons) {
  p    <- p_lags[as.character(h)]
  y    <- accum_forward(core, h)
  XL   <- sapply(0:p, function(j) lag_vec(core, j))
  origins <- first_origin:(T_ - h)          # y_t must be observable for evaluation
  
  # AR forecasts (do not depend on k)
  f_ar <- sapply(origins, function(t) {
    train <- if (realized_only) 1:(t - h) else 1:(t - 1)
    ols_forecast(y, XL, train, t)
  })
  
  for (k in pc_sets) {
    f_arx <- sapply(origins, function(t) {
      train <- if (realized_only) 1:(t - h) else 1:(t - 1)
      Z <- cbind(XL[1:t, , drop = FALSE], recursive_pcs(t, k))
      ols_forecast(y[1:t], Z, train, t)
    })
    yt  <- y[origins]
    msfe_ar  <- mean((yt - f_ar)^2)
    msfe_arx <- mean((yt - f_arx)^2)
    cw  <- clark_west(yt, f_ar, f_arx, h)
    results[[length(results) + 1]] <- data.frame(
      h = h, n_pcs = k, n_forecasts = length(origins),
      MSFE_AR = msfe_ar, MSFE_ARX = msfe_arx, ratio = msfe_arx / msfe_ar,
      CW_stat = cw[["CW"]], CW_pvalue = cw[["p"]], reject_10 = cw[["p"]] < alpha)
    forecast_detail[[length(forecast_detail) + 1]] <- data.frame(
      data = d$data[origins], h = h, n_pcs = k, y_true = yt,
      y_hat_ar = f_ar, y_hat_arx = f_arx)
    cat(sprintf("h = %2d, PCs = %2d done\n", h, k))
  }
}

res <- do.call(rbind, results)
det <- do.call(rbind, forecast_detail)

# ---- Table 7 ----------------------------------------------------------------
lab  <- c(`1` = "PC1", `4` = "PC1--PC4", `10` = "PC1--PC10")
cell <- function(x) sprintf("%.4f%s [%.3f]", x$ratio, ifelse(x$reject_10, "*", " "), x$CW_pvalue)
tab7 <- data.frame(Components = lab[as.character(pc_sets)])
for (h in horizons) tab7[[paste0("h = ", h)]] <-
  sapply(pc_sets, function(k) cell(res[res$h == h & res$n_pcs == k, ]))

cat("\nTable 7 - Out-of-sample: MSFE ratio ARX/AR and Clark-West p-value [ ]\n")
cat("* rejects H0 of no predictive content at 10% (one-sided)\n")
cat(sprintf("Estimation window: %s\n\n",
            if (realized_only) "realized targets only (s <= t-h)" else "rows 1..t-1 (as in the paper)"))
print(tab7, row.names = FALSE, right = FALSE)

dir.create(output_dir, showWarnings = FALSE)
write.csv(res, file.path(output_dir, "table7_clark_west.csv"), row.names = FALSE)
write.csv(det, file.path(output_dir, "table7_forecasts_detail.csv"), row.names = FALSE)
cat(sprintf("\nSaved: %s/table7_clark_west.csv, %s/table7_forecasts_detail.csv\n",
            output_dir, output_dir))