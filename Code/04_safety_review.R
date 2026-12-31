# 04 - Safety review: serious and other adverse events by arm (MedDRA terms)
# Open the project via the .Rproj file. Needs: Data/NCT00463788.json
library(jsonlite); library(dplyr); library(purrr); library(tidyr); library(tibble)

trial <- fromJSON("Data/NCT00463788.json", simplifyVector = FALSE)
r <- trial$resultsSection
g <- function(x, ...) { v <- pluck(x, ...); if (is.null(v)) NA_character_ else as.character(v) }

groups <- map_chr(r$adverseEventsModule$eventGroups, "id")
stopifnot(identical(groups, c("EG000", "EG001", "EG002")))   # combination, cisplatin alone, crossover

events <- function(ev, type) map_dfr(ev, function(e) map_dfr(e$stats, ~tibble(
  type = type, term = e$term, organ_system = g(e, "organSystem"),
  id = .x$groupId, n = .x$numAffected, N = .x$numAtRisk)))

wide <- bind_rows(events(r$adverseEventsModule$seriousEvents, "Serious"),
                  events(r$adverseEventsModule$otherEvents, "Other")) %>%
  mutate(arm = recode(id, EG000 = "combo", EG001 = "cis", EG002 = "switch")) %>%
  select(-id) %>%
  pivot_wider(names_from = arm, values_from = c(n, N)) %>%
  mutate(pct_combo = round(100 * n_combo / N_combo, 1),
         pct_cis   = round(100 * n_cis / N_cis, 1),
         diff_pp   = round(pct_combo - pct_cis, 1)) %>%
  select(type, organ_system, term, n_combo, n_cis, n_switch, pct_combo, pct_cis, diff_pp)

serious <- wide %>% filter(type == "Serious") %>% arrange(desc(n_combo + n_cis), desc(n_combo))
other   <- wide %>% filter(type == "Other") %>% arrange(desc(abs(diff_pp)))

N_combo <- r$adverseEventsModule$eventGroups[[1]]$seriousNumAtRisk
N_cis   <- r$adverseEventsModule$eventGroups[[2]]$seriousNumAtRisk

md_table <- function(df, headers) c(
  paste0("| ", paste(headers, collapse = " | "), " |"),
  paste0("|", paste(rep("---", length(headers)), collapse = "|"), "|"),
  apply(df, 1, function(x) paste0("| ", paste(x, collapse = " | "), " |")))
fmt <- function(n, pct) sprintf("%d (%.1f%%)", n, pct)

serious_md <- serious %>% slice_head(n = 10) %>%
  transmute(Term = term, `Cisplatin + cetuximab` = fmt(n_combo, pct_combo),
            `Cisplatin alone` = fmt(n_cis, pct_cis), `Crossover group (n)` = n_switch)
other_md <- other %>% filter(abs(diff_pp) >= 10) %>%
  transmute(Term = term, `Cisplatin + cetuximab` = fmt(n_combo, pct_combo),
            `Cisplatin alone` = fmt(n_cis, pct_cis), `Difference (points)` = sprintf("%+.1f", diff_pp))

out <- c(
  "## Safety review", "",
  sprintf("Safety population: %d on cisplatin + cetuximab, %d on cisplatin alone (participants who received at least one dose).", N_combo, N_cis), "",
  sprintf("The registry lists %d serious adverse event terms and %d other (non-serious) terms.", nrow(serious), nrow(other)), "",
  "### Most frequent serious adverse events (patients, % of arm)", "",
  md_table(serious_md, names(serious_md)), "",
  "### Other adverse events with the largest differences between arms (10 percentage points or more)", "",
  md_table(other_md, names(other_md)), "",
  "**How to read this.** Terms are MedDRA-coded. The registry lists non-serious events only when they occurred in at least 5% of any group, and assessment was non-systematic. A patient can appear under several terms. Numbers are small and nothing is adjusted for multiple comparisons, so differences are descriptive, not tested.")

dir.create("Output/tables", recursive = TRUE, showWarnings = FALSE)
write.csv(serious, "Output/tables/serious_events_by_arm.csv", row.names = FALSE)
write.csv(other, "Output/tables/other_events_by_arm.csv", row.names = FALSE)
writeLines(out, "Output/safety_review.md")
cat("Saved Output/safety_review.md and 2 tables\n")