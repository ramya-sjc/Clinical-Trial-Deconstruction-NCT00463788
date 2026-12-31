# 01 - Extract and structure trial data from the ClinicalTrials.gov JSON (NCT00463788)
# Open the project via the .Rproj file so "Data/NCT00463788.json" resolves.
library(jsonlite); library(dplyr); library(purrr); library(tidyr); library(tibble)

trial <- fromJSON("Data/NCT00463788.json", simplifyVector = FALSE)
p <- trial$protocolSection
r <- trial$resultsSection

# safe getter: returns NA instead of NULL when a field is missing
g <- function(x, ...) { v <- pluck(x, ...); if (is.null(v)) NA_character_ else as.character(v) }

# 1. Overview ---------------------------------------------------------------
overview <- tibble(
  nct_id = g(p, "identificationModule", "nctId"),
  acronym = g(p, "identificationModule", "acronym"),
  sponsor = g(p, "sponsorCollaboratorsModule", "leadSponsor", "name"),
  phase = g(p, "designModule", "phases", 1),
  allocation = g(p, "designModule", "designInfo", "allocation"),
  masking = g(p, "designModule", "designInfo", "maskingInfo", "masking"),
  enrolment = g(p, "designModule", "enrollmentInfo", "count"),
  start = g(p, "statusModule", "startDateStruct", "date"),
  primary_completion = g(p, "statusModule", "primaryCompletionDateStruct", "date"),
  completion = g(p, "statusModule", "completionDateStruct", "date"),
  results_first_submitted = g(p, "statusModule", "resultsFirstSubmitDate"),
  has_dmc = g(p, "oversightModule", "oversightHasDmc"),
  n_sites = length(p$contactsLocationsModule$locations)
)

# 2. Arms and registered outcomes --------------------------------------------
arms <- map_dfr(p$armsInterventionsModule$armGroups,
                ~tibble(arm = g(.x, "label"), type = g(.x, "type"), description = g(.x, "description")))

registered_outcomes <- bind_rows(
  map_dfr(p$outcomesModule$primaryOutcomes,
          ~tibble(level = "Primary", measure = g(.x, "measure"), time_frame = g(.x, "timeFrame"))),
  map_dfr(p$outcomesModule$secondaryOutcomes,
          ~tibble(level = "Secondary", measure = g(.x, "measure"), time_frame = g(.x, "timeFrame")))
)

# 3. Participant flow ---------------------------------------------------------
fg <- map_dfr(r$participantFlowModule$groups, ~tibble(id = .x$id, group = .x$title))
period <- r$participantFlowModule$periods[[1]]
flow <- bind_rows(
  map_dfr(period$milestones, function(m)
    map_dfr(m$achievements, ~tibble(step = m$type, id = .x$groupId, n = as.integer(.x$numSubjects)))),
  map_dfr(period$dropWithdraws, function(m)
    map_dfr(m$reasons, ~tibble(step = paste("Discontinued:", m$type), id = .x$groupId, n = as.integer(.x$numSubjects))))
) %>% left_join(fg, by = "id") %>% select(step, group, n)
flow_wide <- pivot_wider(flow, names_from = group, values_from = n)

# 4. Outcome results and the registry's own statistical analyses -------------
results <- map_dfr(r$outcomeMeasuresModule$outcomeMeasures, function(m) {
  grp <- map_dfr(m$groups, ~tibble(id = .x$id, group = .x$title))
  map_dfr(m$classes, function(cl) map_dfr(cl$categories, function(ca)
    map_dfr(ca$measurements, ~tibble(
      outcome = m$title, level = m$type, unit = m$unitOfMeasure, id = .x$groupId,
      value = as.numeric(.x$value),
      lower = as.numeric(g(.x, "lowerLimit")), upper = as.numeric(g(.x, "upperLimit")))))) %>%
    left_join(grp, by = "id")
}) %>% select(level, outcome, group, value, lower, upper, unit)

analyses <- map_dfr(r$outcomeMeasuresModule$outcomeMeasures, function(m)
  map_dfr(m$analyses, ~tibble(
    outcome = m$title, method = g(.x, "statisticalMethod"), parameter = g(.x, "paramType"),
    estimate = as.numeric(g(.x, "paramValue")),
    ci_low = as.numeric(g(.x, "ciLowerLimit")), ci_high = as.numeric(g(.x, "ciUpperLimit")),
    p_value = as.numeric(g(.x, "pValue")))))

# 5. Adverse events (MedDRA-coded), long format -------------------------------
eg <- map_dfr(r$adverseEventsModule$eventGroups, ~tibble(id = .x$id, group = .x$title))
ae_long <- function(events, type) map_dfr(events, function(e)
  map_dfr(e$stats, ~tibble(
    type = type, term = e$term, organ_system = g(e, "organSystem"), vocabulary = g(e, "sourceVocabulary"),
    id = .x$groupId, n_affected = .x$numAffected, n_at_risk = .x$numAtRisk)))

adverse_events <- bind_rows(
  ae_long(r$adverseEventsModule$seriousEvents, "Serious"),
  ae_long(r$adverseEventsModule$otherEvents, "Other")
) %>%
  left_join(eg, by = "id") %>%
  mutate(pct = round(100 * n_affected / n_at_risk, 1)) %>%
  select(type, organ_system, term, group, n_affected, n_at_risk, pct)

# 6. Sites --------------------------------------------------------------------
sites <- map_dfr(p$contactsLocationsModule$locations,
                 ~tibble(facility = g(.x, "facility"), city = g(.x, "city"),
                         country = g(.x, "country"), status = g(.x, "status")))

# 7. Checks - these should match what you expect from the registry page ---------
cat("Sites:", nrow(sites), "(expect 46)\n")
cat("Adverse event rows:", nrow(adverse_events), "(expect 345); distinct terms:",
    n_distinct(adverse_events$term), "(expect 97)\n")
print(as.data.frame(t(overview)))
print(flow_wide, n = 30)
print(as.data.frame(results))
print(as.data.frame(analyses))
print(count(sites, country, sort = TRUE))

# 8. Save the tables for the repo -----------------------------------------------
dir.create("Output/tables", recursive = TRUE, showWarnings = FALSE)
tables <- list(overview = overview, arms = arms, registered_outcomes = registered_outcomes,
               participant_flow = flow_wide, outcome_results = results,
               registry_analyses = analyses, adverse_events = adverse_events, sites = sites)
iwalk(tables, ~write.csv(.x, file.path("Output/tables", paste0(.y, ".csv")), row.names = FALSE))
cat("Saved", length(tables), "tables to Output/tables/\n")