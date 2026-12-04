## Extension: transhumant pastoralism and the effect of territorial division in Africa
## Builds on Cederman, Rüegger & Schvitz (2022) using transhumant pastoralism measure from McGuirk & Nunn (2025)

# Run once to install packages
# install.packages("webshot2")

library(haven)
library(modelsummary)

# Folder for saved tables and figures
dir.create("Final Stuff", showWarnings = FALSE)

## Step 1: build transhumant pastoralism measure for Murdock groups

# Murdock group data from Cederman et al. replication package
murdock <- read_dta("Cederman, Ruegger, Schvitz Replication/murdock_analysis.dta")

# Ethnographic Atlas variables for each Murdock group from McGuirk & Nunn replication package
ethnicity <- read_dta("McGuirk and Nunn Replication/processed_ethnicity.dta")
ethnicity <- ethnicity[, c("MAP_name", "v4", "v40", "EA_settlement")]

# Mobility: 1 if nomadic or seminomadic (settlement codes 1-2), 0 otherwise
ethnicity$nomadic <- ifelse(is.na(ethnicity$EA_settlement), NA,
                            as.numeric(ethnicity$EA_settlement %in% 1:2))

# Herding dependence: midpoint of each v4 band
ethnicity$herding <- c(2.5, 10.5, 20.5, 30.5, 40.5, 50.5, 60.5, 70.5, 80.5, 92)[ethnicity$v4 + 1] / 100

# Herd animals: 1 if large herd animals, 0 if pigs or none; code 0 treated as missing
ethnicity$v40[ethnicity$v40 == 0] <- NA
ethnicity$herd_animals <- ifelse(is.na(ethnicity$v40), NA,
                                 as.numeric(ethnicity$v40 >= 3 & ethnicity$v40 <= 7))

# Transhumant pastoralism: product of three variables above
ethnicity$pastoral <- ethnicity$herding * ethnicity$herd_animals * ethnicity$nomadic

# Attach measure to Murdock groups by name
murdock <- merge(murdock, ethnicity, by.x = "name", by.y = "MAP_name", all.x = TRUE)

## Step 2: link measure to ethnic communities (EPR groups)

# Segment-year data, with peace-year terms and authors' sample restriction, Africa only
seg <- read_dta("Cederman, Ruegger, Schvitz Replication/epr_segment_level_analysis.dta")
seg$pys  <- seg$peaceyears
seg$pys2 <- seg$peaceyears^2
seg$pys3 <- seg$peaceyears^3
seg_africa <- subset(seg, isrelevant == 1 & status_monopoly == 0 & status_dominant == 0 &
                       !is.na(seg_area_sqkm) &
                       ((countries_gwid >= 400 & countries_gwid <= 626) | countries_gwid == 651))

# Concordance listing which Murdock groups make up each EPR group (McGuirk & Nunn)
concord <- read_dta("McGuirk and Nunn Replication/source_EPRtoMurdockMap_Concordance.dta")
concord <- merge(concord, murdock[, c("name", "pastoral")],
                 by.x = "namemurdock", by.y = "name")

# One value per EPR group: highest among its Murdock groups
# (a community is coded transhumant pastoral if any part of it is)
epr_pastoral <- aggregate(pastoral ~ cowgroupid, data = concord, FUN = max)
names(epr_pastoral) <- c("gwgroupid", "pastoral")

# Attach to segment data; keep segments with a pastoralism value
sample_comm <- merge(seg_africa, epr_pastoral, by = "gwgroupid")

# Checks: 234 African EPR groups before linking; 150 linked; 23 pastoral; 89 conflict onsets
length(unique(seg_africa$gwgroupid))
length(unique(sample_comm$gwgroupid))
length(unique(sample_comm$gwgroupid[sample_comm$pastoral > 0]))
sum(sample_comm$onset_do_flag, na.rm = TRUE)

## Step 3: does pastoralism confound or moderate the effect of fractionalization?

# Fractionalization (H1), pastoralism added, then interacted
m1 <- glm(onset_do_flag ~ tfrac + pastoral + ln_ag_area_sqkm + ag_incidence_flag_lag +
            status_excl + downgraded2 + rbal + warhist + ln_capdist +
            ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
            pys + pys2 + pys3,
          data = sample_comm, family = binomial)
m2 <- glm(onset_do_flag ~ tfrac * pastoral + ln_ag_area_sqkm + ag_incidence_flag_lag +
            status_excl + downgraded2 + rbal + warhist + ln_capdist +
            ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
            pys + pys2 + pys3,
          data = sample_comm, family = binomial)

# Fractionalization increase since 1946 (H2), pastoralism added, then interacted
m3 <- glm(onset_do_flag ~ tfrac_incr_post1946 + pastoral + ln_ag_area_sqkm + ag_incidence_flag_lag +
            status_excl + downgraded2 + rbal + warhist + ln_capdist +
            ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
            pys + pys2 + pys3,
          data = sample_comm, family = binomial)
m4 <- glm(onset_do_flag ~ tfrac_incr_post1946 * pastoral + ln_ag_area_sqkm + ag_incidence_flag_lag +
            status_excl + downgraded2 + rbal + warhist + ln_capdist +
            ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
            pys + pys2 + pys3,
          data = sample_comm, family = binomial)

# Fragility check: same model without Afar
m5 <- glm(onset_do_flag ~ tfrac_incr_post1946 * pastoral + ln_ag_area_sqkm + ag_incidence_flag_lag +
            status_excl + downgraded2 + rbal + warhist + ln_capdist +
            ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
            pys + pys2 + pys3,
          data = subset(sample_comm, groupname != "Afar"), family = binomial)

# Table 7: extension models
ext_table <- modelsummary(
  list("(1)" = m1, "(2)" = m2, "(3)" = m3, "(4)" = m4, "(5) Without Afar" = m5),
  vcov = ~ag_id,
  coef_map = c("tfrac"                        = "Fractionalization",
               "tfrac_incr_post1946"          = "Fractionalization increase since 1946",
               "pastoral"                     = "Transhumant pastoralism",
               "tfrac:pastoral"               = "Fractionalization × pastoralism",
               "tfrac_incr_post1946:pastoral" = "Frac. increase × pastoralism"),
  gof_map = list(list(raw = "logLik", clean = "Log likelihood", fmt = 3),
                 list(raw = "nobs",   clean = "Observations",   fmt = 0)),
  stars = c("*" = 0.05, "**" = 0.01, "***" = 0.001),
  fmt = 3,
  notes = c("Logit models; African group segments with a pastoralism value. AG-clustered standard errors in parentheses.",
            "All models include the controls from the article's Table 1 and peace-year terms (not shown).",
            "Pastoralism: McGuirk and Nunn (2025) measure; highest value among each EPR group's Murdock groups."),
  title = "Table 7: Transhumant pastoralism and the effect of fractionalization on conflict onset"
)
ext_table

## Step 4: why interaction is fragile (Figure 3)

# One row per EPR group: largest fractionalization increase, whether it is pastoral
grp <- aggregate(tfrac_incr_post1946 ~ gwgroupid + groupname + pastoral,
                 data = sample_comm, FUN = max)
grp$type <- ifelse(grp$pastoral > 0, "Transhumant pastoral", "Not pastoral")

png("Final Stuff/extension_figure_3.png", width = 7, height = 6, units = "in", res = 300)
par(mar = c(5, 5, 4, 2))
set.seed(1)
stripchart(tfrac_incr_post1946 ~ type, data = grp,
           method = "jitter", jitter = 0.15, vertical = TRUE,
           pch = 16, col = c("grey50", "black"), cex = 1.2, xlim = c(0.5, 2.9),
           ylab = "Largest fractionalization increase since 1946",
           main = "Figure 3: Fractionalization increase by community type\n(one point per EPR group, African sample)")

# Label pastoral groups with a meaningful increase
labeled <- grp[grp$type == "Transhumant pastoral" & grp$tfrac_incr_post1946 > 0.05, ]
text(2.2, labeled$tfrac_incr_post1946, labeled$groupname, adj = 0, cex = 0.8)
dev.off()

## Table 6: summary of extension results, one row per question
extension_summary <- data.frame(
  "Question" = c("Does pastoralism confound the effect of fractionalization?",
                 "Does pastoralism moderate the effect of fractionalization?",
                 "Does pastoralism moderate the effect of fractionalization increase?",
                 "Is that interaction robust?"),
  "Evidence" = c("Table 7, models 1 and 3",
                 "Table 7, model 2",
                 "Table 7, model 4",
                 "Table 7, model 5; Figure 3"),
  "Finding" = c("No: pastoralism is not significant in either model",
                "No detectable interaction",
                "Negative and significant interaction",
                "No: it reverses without the Afar; only three pastoral groups experienced a meaningful increase"),
  check.names = FALSE)

ext_summary_table <- datasummary_df(extension_summary,
                                    title = "Table 6: Summary of extension results")
ext_summary_table

## Save the tables
tinytable::save_tt(ext_summary_table, "Final Stuff/extension_table_6.png", overwrite = TRUE)
tinytable::save_tt(ext_table,         "Final Stuff/extension_table_7.png", overwrite = TRUE)