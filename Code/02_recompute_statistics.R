# 02 - Recompute the headline statistics and check them against the registry
# Open the project via the .Rproj file. Needs: Data/NCT00463788.json
library(jsonlite); library(dplyr); library(purrr)

trial <- fromJSON("Data/NCT00463788.json", simplifyVector = FALSE)
r  <- trial$resultsSection
om <- r$outcomeMeasuresModule$outcomeMeasures

# --- 1. Primary endpoint: best overall response ------------------------------
bor <- om[[1]]
stopifnot(grepl("Best Overall Response", bor$title))

n_arm <- as.integer(map_chr(bor$denoms[[1]]$counts, "value"))                          # 115, 58
pct   <- as.numeric(map_chr(bor$classes[[1]]$categories[[1]]$measurements, "value"))   # 20.0, 10.3
stopifnot(identical(map_chr(bor$denoms[[1]]$counts, "groupId"), c("OG000", "OG001")))

# The registry reports percentages, so back out the counts (and check they round back)
events <- round(n_arm * pct / 100)                                                     # 23, 6
stopifnot(all(abs(100 * events / n_arm - pct) < 0.05))

# Exact (Clopper-Pearson) 95% CIs - should match the registry's CIs
ci <- function(x, n) round(100 * binom.test(x, n)$conf.int, 1)
cat("Combination:", events[1], "/", n_arm[1], "=", pct[1], "% CI", ci(events[1], n_arm[1]), "\n")
cat("Cisplatin  :", events[2], "/", n_arm[2], "=", pct[2], "% CI", ci(events[2], n_arm[2]), "\n")

# Odds ratio, unstratified (the registry used Cochran-Mantel-Haenszel, stratified by line of therapy)
tab <- matrix(c(events[1], n_arm[1] - events[1], events[2], n_arm[2] - events[2]), 2, byrow = TRUE)
or  <- (tab[1, 1] * tab[2, 2]) / (tab[1, 2] * tab[2, 1])
se  <- sqrt(sum(1 / tab))
cat("Odds ratio:", round(or, 2), " Wald 95% CI:", round(exp(log(or) + c(-1, 1) * 1.96 * se), 2), "\n")
cat("Fisher exact p:", round(fisher.test(tab)$p.value, 3), "\n")
cat("Absolute difference (percentage points):", round(100 * (events[1] / n_arm[1] - events[2] / n_arm[2]), 1), "\n")

# Does the combination arm's CI include the 20% threshold in the README?
cat("20% inside combination CI?", ci(events[1], n_arm[1])[1] <= 20 && 20 <= ci(events[1], n_arm[1])[2], "\n")

# --- 2. Hazard ratios: recover the p-value from the reported CI --------------
hr_check <- function(hr, lo, hi) {
  se <- (log(hi) - log(lo)) / (2 * 1.96)
  z  <- log(hr) / se
  round(2 * pnorm(-abs(z)), 4)
}
hr_table <- map_dfr(om, function(m) map_dfr(m$analyses, function(a) {
  if (!grepl("Hazard", a$paramType)) return(NULL)
  tibble(outcome = m$title, HR = as.numeric(a$paramValue),
         ci_low = as.numeric(a$ciLowerLimit), ci_high = as.numeric(a$ciUpperLimit),
         p_registry = as.numeric(a$pValue),
         p_recomputed = hr_check(as.numeric(a$paramValue), as.numeric(a$ciLowerLimit), as.numeric(a$ciUpperLimit)))
}))
print(as.data.frame(hr_table))

# --- 3. Safety: serious and other adverse events by arm ----------------------
eg <- r$adverseEventsModule$eventGroups[1:2]   # combination and cisplatin-only (third group is the crossover)
ae <- map_dfr(eg, ~tibble(group = .x$title, serious = .x$seriousNumAffected,
                          other = .x$otherNumAffected, at_risk = .x$seriousNumAtRisk))
ae <- mutate(ae, serious_pct = round(100 * serious / at_risk, 1), other_pct = round(100 * other / at_risk, 1))
print(as.data.frame(ae))
sae_tab <- matrix(c(ae$serious[1], ae$at_risk[1] - ae$serious[1],
                    ae$serious[2], ae$at_risk[2] - ae$serious[2]), 2, byrow = TRUE)
cat("Serious AE risk ratio:", round((ae$serious[1] / ae$at_risk[1]) / (ae$serious[2] / ae$at_risk[2]), 2),
    " Fisher p:", round(fisher.test(sae_tab)$p.value, 3), "\n")

# --- 4. Save the results tables ------------------------------------------------
dir.create("Output/tables", recursive = TRUE, showWarnings = FALSE)
write.csv(hr_table, "Output/tables/hazard_ratio_checks.csv", row.names = FALSE)
write.csv(ae, "Output/tables/adverse_events_by_arm.csv", row.names = FALSE)
cat("Saved 2 tables to Output/tables/\n")