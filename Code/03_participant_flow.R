# 03 - Participant flow: diagram (Mermaid) and discontinuation table, built from the JSON
# Open the project via the .Rproj file. Needs: Data/NCT00463788.json
library(jsonlite); library(dplyr); library(purrr); library(tibble)

trial <- fromJSON("Data/NCT00463788.json", simplifyVector = FALSE)
p <- trial$protocolSection
r <- trial$resultsSection

n_rand <- as.integer(p$designModule$enrollmentInfo$count)           # 181 randomised

fg <- r$participantFlowModule$groups
stopifnot(identical(map_chr(fg, "id"), c("FG000", "FG001")))        # combination first, cisplatin second
period <- r$participantFlowModule$periods[[1]]

milestone <- function(type) {
  m <- keep(period$milestones, ~.x$type == type)[[1]]
  map_int(m$achievements, ~as.integer(.x$numSubjects))
}
started     <- milestone("STARTED")
treated     <- milestone("Treated")
completed   <- milestone("COMPLETED")
not_comp    <- milestone("NOT COMPLETED")
not_treated <- started - treated
excluded    <- n_rand - sum(started)                                 # 181 - 173 = 8

# Crossover group: cisplatin participants who switched to cetuximab (from the safety groups)
eg <- r$adverseEventsModule$eventGroups
stopifnot(grepl("Switched", eg[[3]]$title))
switched <- eg[[3]]$seriousNumAtRisk

# Reasons for not completing, by arm
reasons <- map_dfr(period$dropWithdraws, function(m)
  tibble(reason = m$type, combination = as.integer(m$reasons[[1]]$numSubjects),
         cisplatin = as.integer(m$reasons[[2]]$numSubjects)))
stopifnot(sum(reasons$combination) == not_comp[1], sum(reasons$cisplatin) == not_comp[2])

# Build the Mermaid diagram and the table as text
fence <- strrep("`", 3)
diagram <- c(
  "flowchart TD",
  sprintf('  A["%d randomised"] --> B["%d excluded<br/>Spanish site 0904 data removed<br/>after GCP misconduct finding"]', n_rand, excluded),
  sprintf('  A --> C["%d in the full analysis set"]', sum(started)),
  sprintf('  C --> D["Cisplatin + cetuximab<br/>%d randomised"]', started[1]),
  sprintf('  C --> E["Cisplatin alone<br/>%d randomised"]', started[2]),
  sprintf('  D --> F["%d treated<br/>%d not treated"]', treated[1], not_treated[1]),
  sprintf('  E --> G["%d treated<br/>%d not treated"]', treated[2], not_treated[2]),
  sprintf('  F --> H["%d completed<br/>%d did not complete"]', completed[1], not_comp[1]),
  sprintf('  G --> I["%d completed<br/>%d did not complete"]', completed[2], not_comp[2]),
  sprintf('  G --> J["%d switched to cetuximab<br/>after progression"]', switched)
)
table_md <- c(
  "| Reason for not completing | Cisplatin + cetuximab | Cisplatin alone |",
  "|---|---|---|",
  sprintf("| %s | %d | %d |", reasons$reason, reasons$combination, reasons$cisplatin),
  sprintf("| **Total** | **%d** | **%d** |", sum(reasons$combination), sum(reasons$cisplatin))
)
out <- c("## Participant flow", "", paste0(fence, "mermaid"), diagram, fence, "",
         "### Why participants did not complete", "", table_md, "",
         "Source: ClinicalTrials.gov record NCT00463788. The registry says data from all participants at Spanish site 0904 were excluded after evidence of misconduct and significant deviations from Good Clinical Practice, which is why 173 of 181 randomised participants were analysed. It does not say which arm the 8 excluded participants were in.")

dir.create("Output", showWarnings = FALSE)
writeLines(out, "Output/participant_flow.md")
cat("Saved Output/participant_flow.md\n")