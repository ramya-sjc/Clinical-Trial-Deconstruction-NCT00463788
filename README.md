# Clinical-Trial-Deconstruction-NCT00463788

**Phase II Oncology Trial Deconstruction and Operational Risk Assessment: Cetuximab + Cisplatin in Triple-Negative Metastatic Breast Cancer (NCT00463788, BALI-1)**

A desk analysis of one real Phase II trial, built from its public ClinicalTrials.gov record. I extracted the record into tables with R, rechecked the headline statistics, reviewed participant flow and safety, and wrote an operational risk assessment. The trial found a higher response rate with the combination that was not statistically significant, a longer progression-free survival, and one Spanish site whose data were excluded for GCP misconduct. This is a registry-based learning project, not trial experience.

## Project Objective
- Extract and structure trial-level data from ClinicalTrials.gov
- Analyse study design logic and endpoint strategy
- Evaluate statistical outcomes
- Assess operational complexity and safety reporting
- Identify potential risk areas from a clinical operations perspective

## Data Source
The ClinicalTrials.gov JSON record for NCT00463788 (BALI-1, sponsor Merck KGaA). The raw file is in `Data/` so the analysis can be traced and reproduced.

## Study Background
A randomised, open-label, parallel-group Phase II trial of cetuximab plus cisplatin versus cisplatin alone in metastatic triple-negative breast cancer (ER-negative, PgR-negative, HER2-negative). Allocation was 2:1. 181 participants were randomised across 46 listed sites in 11 countries, from June 2007 to a data cut-off in July 2009.

**Experimental arm:** cetuximab (400 mg/m² initial dose, then 250 mg/m² weekly, IV) plus cisplatin (75 mg/m² every 3 weeks, up to 6 cycles).
**Control arm:** cisplatin (75 mg/m² every 3 weeks, up to 6 cycles), with the option to switch to the combination on progression.

**Primary objective:** whether cetuximab + cisplatin improves best overall response (BOR) compared with cisplatin alone, and whether the response exceeds a predefined threshold of 0.2.
**Secondary objectives:** progression-free survival (PFS), overall survival (OS), time to response (TTR) and safety.

## Key Results (from the registry)
| Outcome | Cisplatin + cetuximab | Cisplatin alone | Comparison |
|---|---|---|---|
| Best overall response | 20.0% (95% CI 13.1 to 28.5) | 10.3% (95% CI 3.9 to 21.2) | OR 2.13 (0.81 to 5.59), p = 0.11 |
| Median PFS | 3.7 months | 1.5 months | HR 0.675 (0.47 to 0.97), p = 0.032 |
| Median OS | 12.9 months | 9.4 months | HR 0.82 (0.56 to 1.20), p = 0.31 |
| Median time to response | 1.4 months | 1.3 months | HR 0.75 (0.26 to 2.17), p = 0.60 |

- I recomputed the response counts (23 of 115 and 6 of 58, backed out from the reported percentages) and the exact confidence intervals, which match the registry. My unstratified odds ratio (2.17) is close to the registry's stratified one (2.13).
- The primary endpoint was not statistically significant. With only 58 participants in the control arm, the intervals are wide. The combination arm's interval (13.1 to 28.5) includes 20%, so these data do not show response clearly above the 0.2 threshold.
- PFS improved, but OS did not clearly differ. Four endpoints were tested without adjustment, so the PFS result is best read as suggestive.

## Participant Flow
181 participants were randomised and 173 were analysed. Data from all participants at Spanish site 0904 were excluded after evidence of misconduct and significant deviations from Good Clinical Practice. Details and a flow diagram: [Output/participant_flow.md](Output/participant_flow.md).

## Safety Review
Serious events were spread thinly: no single term affected more than 6 patients. Overall, 36.0% of the combination arm and 22.8% of the cisplatin-only arm had a serious event (p = 0.12, not significant). The largest differences were in non-serious events, such as rash (49.1% vs 1.8%), which is typical of drugs that block EGFR. Details: [Output/safety_review.md](Output/safety_review.md).

## Operational Risk Assessment
Site 0904, sites by country, a rough enrolment rate and an 8-item risk register: [Output/operational_risk.md](Output/operational_risk.md).

## Lessons for Trial Delivery
What this trial taught me about running one, and what I would ask or watch for:
- **Site quality can change the final dataset.** One site's misconduct removed 8 of 181 participants (4.4%) from the analysis. Monitoring should be risk-based and started early.
- **Design choices show up in the result.** A 2:1 split left 58 control participants and a wide interval, and the primary endpoint was not significant. Thus, the sample size reasoning matters.
- **Open-label trials need extra safeguards.** The record says there was no data monitoring committee. I would want independent review of safety data and, where possible, of response assessments.
- **Crossover affects what you can conclude.** 31 of 57 treated cisplatin-only participants switched to cetuximab. How this is handled should be decided in the analysis plan.
- **Many small sites cost more to run.** 46 sites enrolled about 3.9 participants each. Site selection and performance tracking are operational decisions, not paperwork.
- **Safety needs support at site level.** About half the combination arm had rash. Clear guidance for sites on managing it helps keep patients on treatment.

Questions I would ask a site team: How are you managing skin reactions? Are source documents and queries up to date? How many eligible patients can you realistically enrol?

## Limitations
- Built from the public registry record only. I did not have the protocol, statistical analysis plan or clinical study report, and I did not have patient-level data, so I could not reproduce survival curves.
- The primary endpoint counts were backed out from reported percentages.
- Sites are anonymised in the record, so site 0904 cannot be identified. The record lists France under removed countries, so the site list may be incomplete.
- Non-serious adverse events are only listed at 5% or more in any group, assessment was non-systematic, and nothing is adjusted for multiple comparisons.
- The enrolment rate is rough because site start dates are not in the record. Risk priorities are my own judgement, not a formal score. I have not checked whether any results-reporting deadline applied.

## How to Reproduce
1. Open the `.Rproj` file in RStudio.
2. Install the packages once: `install.packages(c("jsonlite", "dplyr", "purrr", "tidyr", "tibble"))`
3. Run the scripts in `Code/` in order, 01 to 05.

```
Data/NCT00463788.json
Code/01_extract_trial_data.R
Code/02_recompute_statistics.R
Code/03_participant_flow.R
Code/04_safety_review.R
Code/05_operational_risk.R
Output/participant_flow.md
Output/safety_review.md
Output/operational_risk.md
Output/tables/   (CSV tables)
```

## How I Worked
The analysis is reproducible R code. I used an AI assistant (Claude) to help write and review the code and to talk through the trial, and I ran every script myself and checked the key numbers against the registry.

## Skills Demonstrated
Clinical protocol interpretation, endpoint evaluation (BOR, PFS, OS, TTR), interpreting statistical outputs (OR, HR, CI, p-values), reviewing MedDRA-coded adverse events, risk-based operational thinking, GCP awareness.
