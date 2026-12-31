# 05 - Operational risk: site 0904, sites by country, enrolment rate, risk register
# Open the project via the .Rproj file. Needs: Data/NCT00463788.json
library(jsonlite); library(dplyr); library(purrr); library(tidyr); library(tibble)

trial <- fromJSON("Data/NCT00463788.json", simplifyVector = FALSE)
p <- trial$protocolSection
r <- trial$resultsSection
g <- function(x, ...) { v <- pluck(x, ...); if (is.null(v)) NA_character_ else as.character(v) }

# --- Numbers pulled from the record -----------------------------------------
n_rand   <- as.integer(p$designModule$enrollmentInfo$count)
period   <- r$participantFlowModule$periods[[1]]
started  <- map_int(keep(period$milestones, ~.x$type == "STARTED")[[1]]$achievements, ~as.integer(.x$numSubjects))
n_fas    <- sum(started)
excluded <- n_rand - n_fas

masking  <- g(p, "designModule", "designInfo", "maskingInfo", "masking")
has_dmc  <- g(p, "oversightModule", "oversightHasDmc")

eg <- r$adverseEventsModule$eventGroups
stopifnot(grepl("Switched", eg[[3]]$title))
sae_pct   <- round(100 * c(eg[[1]]$seriousNumAffected / eg[[1]]$seriousNumAtRisk,
                           eg[[2]]$seriousNumAffected / eg[[2]]$seriousNumAtRisk), 1)
n_cis_trt <- eg[[2]]$seriousNumAtRisk
n_switch  <- eg[[3]]$seriousNumAtRisk

rash <- keep(r$adverseEventsModule$otherEvents, ~.x$term == "Rash")[[1]]$stats
rash_pct <- round(100 * c(rash[[1]]$numAffected / rash[[1]]$numAtRisk,
                          rash[[2]]$numAffected / rash[[2]]$numAtRisk), 1)

ae_drop <- keep(period$dropWithdraws, ~.x$type == "Adverse Event")[[1]]$reasons
ae_drop <- map_int(ae_drop, ~as.integer(.x$numSubjects))

bor <- r$outcomeMeasuresModule$outcomeMeasures[[1]]
cis_ci <- as.numeric(c(bor$classes[[1]]$categories[[1]]$measurements[[2]]$lowerLimit,
                       bor$classes[[1]]$categories[[1]]$measurements[[2]]$upperLimit))
or_p   <- bor$analyses[[1]]$pValue

# Sites and countries
sites <- map_dfr(p$contactsLocationsModule$locations,
                 ~tibble(facility = g(.x, "facility"), city = g(.x, "city"), country = g(.x, "country")))
by_country <- count(sites, country, sort = TRUE) %>% rename(Sites = n, Country = country) %>% select(Country, Sites)
n_sites <- nrow(sites); n_countries <- nrow(by_country)
removed <- unlist(trial$derivedSection$miscInfoModule$removedCountries)

# Enrolment period, read from the primary outcome time frame text
tf <- p$outcomesModule$primaryOutcomes[[1]]$timeFrame
d  <- regmatches(tf, gregexpr("[0-9]{1,2} [A-Za-z]+ [0-9]{4}", tf))[[1]]
to_date <- function(x) { s <- strsplit(x, " ")[[1]]
as.Date(sprintf("%s-%02d-%02d", s[3], match(s[2], month.name), as.integer(s[1]))) }
first_rand <- to_date(d[1]); cutoff <- to_date(d[2])
months   <- as.numeric(cutoff - first_rand) / 30.44
per_site <- n_rand / n_sites
rate     <- per_site / months

# Results reporting gap
pc  <- as.Date(paste0(g(p, "statusModule", "primaryCompletionDateStruct", "date"), "-01"))
rs  <- as.Date(g(p, "statusModule", "resultsFirstSubmitDate"))
gap <- as.numeric(rs - pc) / 30.44

# --- Risk register -----------------------------------------------------------
register <- tribble(
  ~ID, ~Priority, ~Risk, ~Evidence_in_record, ~Effect, ~What_I_would_monitor, ~What_I_would_do,
  "R1", "High", "GCP non-compliance at a site",
  sprintf("Data from all participants at Spanish site 0904 were excluded after evidence of misconduct. %d of %d randomised participants (%.1f%%) were removed from the analysis.", excluded, n_rand, 100 * excluded / n_rand),
  "Lost data, weaker credibility, and extra work for the sponsor and health authority",
  "Protocol deviations, data queries and monitoring findings per site; unusual patterns in a site's data",
  "Risk-based monitoring with early source data checks, a for-cause audit when signals appear, retraining or closing the site",
  "R2", "Medium", "Small control arm from 2:1 allocation",
  sprintf("%d vs %d participants analysed. The control arm response rate has a wide interval (%.1f%% to %.1f%%) and the primary comparison gave p = %s.", started[1], started[2], cis_ci[1], cis_ci[2], or_p),
  "Low precision, so a real difference could be missed",
  "Whether both arms stay informative as enrolment proceeds",
  "Check the sample size reasoning before the trial starts and decide in advance how a small control arm will be handled",
  "R3", "Medium", "Open-label design",
  sprintf("Masking is '%s'. The registry does not say whether responses were reviewed centrally.", masking),
  "Investigators know the treatment, so response assessment could be biased",
  "Consistency of response assessments across sites",
  "Use independent central review of scans where possible",
  "R4", "Medium", "Crossover from cisplatin alone to cetuximab",
  sprintf("%d of %d treated cisplatin-only participants (%.0f%%) switched to cetuximab.", n_switch, n_cis_trt, 100 * n_switch / n_cis_trt),
  "Can blur the overall survival comparison between arms",
  "How many switch, and when",
  "Decide in the analysis plan how switching will be handled",
  "R5", "High", "No data monitoring committee",
  sprintf("The record says a data monitoring committee was not used (oversightHasDmc = %s). Serious events: %.1f%% vs %.1f%%.", has_dmc, sae_pct[1], sae_pct[2]),
  "No independent review of accumulating safety data in an open-label trial",
  "Serious event rates and treatment stops due to adverse events, by arm, over time",
  "Set up an independent committee or safety review group",
  "R6", "Medium", "Many sites with few patients each",
  sprintf("%d listed sites in %d countries and %d participants, about %.1f per site.", n_sites, n_countries, n_rand, per_site),
  "Higher monitoring and training cost per patient, and uneven quality between sites",
  "Enrolment per site and time to site activation",
  "Close poor-enrolling sites early and focus monitoring on higher-risk sites",
  "R7", "Medium", "Treatment toxicity burden",
  sprintf("Rash in %.1f%% vs %.1f%%. Stopped for adverse events: %d of %d vs %d of %d.", rash_pct[1], rash_pct[2], ae_drop[1], started[1], ae_drop[2], started[2]),
  "Skin reactions can lead to dose changes, dropouts and a worse patient experience",
  "Skin and magnesium-related reports, dose changes",
  "Give sites clear guidance on managing skin reactions and monitoring magnesium",
  "R8", "Low", "Slow results reporting",
  sprintf("Primary completion was %s and results were first submitted %s, about %.0f months later. I have not checked whether a deadline applied.", format(pc, "%Y-%m"), format(rs, "%Y-%m-%d"), gap),
  "Delayed transparency",
  "Reporting dates against the requirements that apply",
  "Plan results disclosure early"
)

md_table <- function(df, headers) c(
  paste0("| ", paste(headers, collapse = " | "), " |"),
  paste0("|", paste(rep("---", length(headers)), collapse = "|"), "|"),
  apply(df, 1, function(x) paste0("| ", paste(x, collapse = " | "), " |")))

out <- c(
  "## Operational risk assessment", "",
  "### Site 0904: what happened", "",
  sprintf("The registry says data from all participants at Spanish site 0904 were excluded from the analyses after evidence of misconduct, with significant deviations from Good Clinical Practice. The exclusion followed a mandate from the Spanish health authority. As a result, %d of the %d randomised participants were analysed and %d (%.1f%%) were excluded.", n_fas, n_rand, excluded, 100 * excluded / n_rand), "",
  "What the record does not say: which arm the 8 excluded participants were in, what the deviations were, or how they were found. The six Spanish sites are all listed as 'Research Site', so site 0904 cannot be identified from the public record.", "",
  "What it shows: one site's compliance failure can remove data from the final analysis. Early signals might include unusual data patterns, repeated protocol deviations, or a site enrolling very quickly. Catching these early is the purpose of risk-based monitoring.", "",
  "### Sites by country", "",
  md_table(by_country, names(by_country)), "",
  sprintf("%d sites in %d countries, including %d in Ireland. %s", n_sites, n_countries, sum(sites$country == "Ireland"),
          if (length(removed)) sprintf("The record lists %s under 'removed countries', so the site list may be incomplete.", paste(removed, collapse = ", ")) else ""), "",
  "### Enrolment rate (rough)", "",
  sprintf("%d participants were randomised between %s and the data cut-off on %s, about %.1f months. That is about %.1f participants per site, or about %.2f per site per month, if all %d listed sites were open for the whole period. Site start dates are not in the record, so the true rate per active site-month is probably higher.",
          n_rand, format(first_rand, "%d %B %Y"), format(cutoff, "%d %B %Y"), months, per_site, rate, n_sites), "",
  "### Risk register", "",
  "Priority is my own judgement from the record. It is not a formal score.", "",
  md_table(register %>% select(ID, Priority, Risk, Evidence_in_record, Effect),
           c("ID", "Priority", "Risk", "Evidence in the record", "Effect")), "",
  md_table(register %>% select(ID, What_I_would_monitor, What_I_would_do),
           c("ID", "What I would monitor", "What I would do")))

dir.create("Output/tables", recursive = TRUE, showWarnings = FALSE)
write.csv(register, "Output/tables/risk_register.csv", row.names = FALSE)
write.csv(by_country, "Output/tables/sites_by_country.csv", row.names = FALSE)
writeLines(out, "Output/operational_risk.md")
cat("Saved Output/operational_risk.md and 2 tables\n")