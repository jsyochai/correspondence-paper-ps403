## Replication of Cederman, Rüegger & Schvitz (2022), R translation of authors' Stata and R replication code
## Covers: Table 1, Figure 7, Table 2, Figure 8, Table 3, Table 5

## Terms used throughout:
##   Published   = values printed in the article
##   Replication = specification in the authors' replication code
##   Corrected   = revised specification (reason stated at each correction)

# Run once to install packages
# install.packages("haven")
# install.packages("sandwich")
# install.packages("lmtest")
# install.packages("modelsummary")
# install.packages("mediation")
# install.packages("webshot2")

library(haven)         # reads Stata (.dta) files
library(sandwich)      # clustered standard errors
library(lmtest)        # model results with clustered standard errors
library(modelsummary)  # regression tables
library(mediation)     # causal mediation analysis (Figure 8)

# Folder for saved tables and figures
dir.create("Final Stuff", showWarnings = FALSE)

# Segment-year dataset, for Tables 1-3 and Figures 7-8
seg <- read_dta("Cederman, Ruegger, Schvitz Replication/epr_segment_level_analysis.dta")

# Peace-year polynomials
seg$pys  <- seg$peaceyears
seg$pys2 <- seg$peaceyears^2
seg$pys3 <- seg$peaceyears^3

# Sample restriction, as in replication code
sample_main <- subset(seg,
                      isrelevant == 1 &
                        status_monopoly == 0 &
                        status_dominant == 0 &
                        !is.na(seg_area_sqkm))

## Table 1: logit models of civil conflict onset
## Reproduces published table exactly; no correction needed
## Discrepancy (article text only): article misreads the signs of GDP and population

# Model 1.1: divided group (yes/no)
m1.1 <- glm(onset_do_flag ~ split + ln_ag_area_sqkm + ag_incidence_flag_lag +
              status_excl + downgraded2 + rbal + warhist + ln_capdist +
              ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
              pys + pys2 + pys3,
            data = sample_main, family = binomial)
se_1.1 <- vcovCL(m1.1, cluster = ~ag_id)   # AG-clustered standard errors
coeftest(m1.1, vcov = se_1.1)

# Model 1.2: fractionalization (Hypothesis 1)
m1.2 <- glm(onset_do_flag ~ tfrac + ln_ag_area_sqkm + ag_incidence_flag_lag +
              status_excl + downgraded2 + rbal + warhist + ln_capdist +
              ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
              pys + pys2 + pys3,
            data = sample_main, family = binomial)
se_1.2 <- vcovCL(m1.2, cluster = ~ag_id)
coeftest(m1.2, vcov = se_1.2)

# Model 1.3: fractionalization increase since 1946 (Hypothesis 2)
m1.3 <- glm(onset_do_flag ~ tfrac_incr_post1946 + ln_ag_area_sqkm + ag_incidence_flag_lag +
              status_excl + downgraded2 + rbal + warhist + ln_capdist +
              ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
              pys + pys2 + pys3,
            data = sample_main, family = binomial)
se_1.3 <- vcovCL(m1.3, cluster = ~ag_id)
coeftest(m1.3, vcov = se_1.3)

# Table 1: all three models, with labels and row order as in article
table1 <- modelsummary(
  list("Model 1.1" = m1.1, "Model 1.2" = m1.2, "Model 1.3" = m1.3),
  vcov = list(se_1.1, se_1.2, se_1.3),
  coef_map = c("split"                 = "Divided group",
               "tfrac"                 = "Fractionalization",
               "tfrac_incr_post1946"   = "Fractionalization increase since 1946",
               "ln_ag_area_sqkm"       = "Territory km2, log",
               "ag_incidence_flag_lag" = "Conflict, lag",
               "status_excl"           = "Exclusion",
               "downgraded2"           = "Downgraded",
               "rbal"                  = "Relative size",
               "warhist"               = "War history",
               "ln_capdist"            = "Distance to capital, log",
               "ln_rgdppc_lag"         = "GDP, lag, log",
               "ln_pop_lag"            = "Population, log",
               "colonial_past"         = "Colonial history",
               "ln_state_age"          = "State age, log",
               "(Intercept)"           = "Constant"),
  gof_map = list(list(raw = "logLik", clean = "Log likelihood", fmt = 3),
                 list(raw = "aic",    clean = "AIC",            fmt = 3),
                 list(raw = "nobs",   clean = "Observations",   fmt = 0)),
  stars = c("*" = 0.05, "**" = 0.01, "***" = 0.001),
  fmt = 3,
  notes = c("Logit models. AG-clustered standard errors in parentheses. Peace-year terms included but not shown.",
            "All coefficients, standard errors, and fit statistics match the article's Table 1 to the third decimal."),
  title = "Table 2: Replication of the article's Table 1, logit models of civil conflict onset"
)
table1

## Figure 7: predicted probability of conflict onset from Model 1.3
## Discrepancy: article says binary controls are held at modes but replication code holds all variables at means

# Values of every variable in Model 1.3's estimation sample
X <- model.matrix(m1.3)

# Replication: every variable at mean
profile_means <- colMeans(X)

# Corrected: binary variables at modes, all other variables at means
profile_modes <- profile_means
profile_modes["ag_incidence_flag_lag"] <- 0
profile_modes["status_excl"]           <- 1
profile_modes["downgraded2"]           <- 0
profile_modes["colonial_past"]         <- 0

# x-axis values: fractionalization increase from 0 to 0.53, as in replication code
frac_values <- seq(0, 0.53, by = 0.01)

# Replication: predicted probabilities and delta-method standard errors
grid_means <- matrix(profile_means, nrow = length(frac_values),
                     ncol = length(profile_means), byrow = TRUE)
colnames(grid_means) <- names(profile_means)
grid_means[, "tfrac_incr_post1946"] <- frac_values
prob_means <- plogis(grid_means %*% coef(m1.3))
se_means   <- prob_means * (1 - prob_means) *
  sqrt(rowSums((grid_means %*% se_1.3) * grid_means))

# Corrected: predicted probabilities and delta-method standard errors
grid_modes <- matrix(profile_modes, nrow = length(frac_values),
                     ncol = length(profile_modes), byrow = TRUE)
colnames(grid_modes) <- names(profile_modes)
grid_modes[, "tfrac_incr_post1946"] <- frac_values
prob_modes <- plogis(grid_modes %*% coef(m1.3))
se_modes   <- prob_modes * (1 - prob_modes) *
  sqrt(rowSums((grid_modes %*% se_1.3) * grid_modes))

png("Final Stuff/replication_figure_7.png", width = 7, height = 6, units = "in", res = 300)

# Replication curve with grey 95% CI band; corrected curve dashed, with dotted 95% CI lines
plot(frac_values, prob_means, type = "n", ylim = c(0, 0.03),
     xlab = "Fractionalization increase since 1946",
     ylab = "Predicted probability (conflict onset)",
     main = "Figure 1: Replication of the article's Figure 7")
polygon(c(frac_values, rev(frac_values)),
        c(prob_means - 1.96 * se_means, rev(prob_means + 1.96 * se_means)),
        col = "grey85", border = NA)
lines(frac_values, prob_means, lwd = 2)
lines(frac_values, prob_modes, lwd = 2, lty = 2)
lines(frac_values, prob_modes - 1.96 * se_modes, lty = 3)
lines(frac_values, prob_modes + 1.96 * se_modes, lty = 3)
abline(h = 0, col = "grey40")
legend("topleft",
       c("Replication (all variables at means)",
         "95% confidence interval, replication",
         "Corrected (binary variables at modes)",
         "95% confidence interval, corrected"),
       lty = c(1, NA, 2, 3), lwd = c(2, NA, 2, 1),
       pch = c(NA, 15, NA, NA), col = c("black", "grey85", "black", "black"),
       pt.cex = 2.5, bty = "n")

dev.off()

## Table 2: logit models of civil conflict onset, 1886 baseline
## Reproduces published table exactly; no correction needed

# Model 2.1: fractionalization increase since 1886
m2.1 <- glm(onset_do_flag ~ tfrac_incr + ln_ag_area_sqkm + ag_incidence_flag_lag +
              status_excl + downgraded2 + rbal + warhist + ln_capdist +
              ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
              pys + pys2 + pys3,
            data = sample_main, family = binomial)
se_2.1 <- vcovCL(m2.1, cluster = ~ag_id)

# Model 2.2: fractionalization increases before and since 1946
m2.2 <- glm(onset_do_flag ~ tfrac_incr_post1946 + tfrac_incr_pre1946 +
              ln_ag_area_sqkm + ag_incidence_flag_lag +
              status_excl + downgraded2 + rbal + warhist + ln_capdist +
              ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
              pys + pys2 + pys3,
            data = sample_main, family = binomial)
se_2.2 <- vcovCL(m2.2, cluster = ~ag_id)

# Model 2.3: fractionalization increase before 1946 only (reverse-causation check)
m2.3 <- glm(onset_do_flag ~ tfrac_incr_pre1946 + ln_ag_area_sqkm + ag_incidence_flag_lag +
              status_excl + downgraded2 + rbal + warhist + ln_capdist +
              ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
              pys + pys2 + pys3,
            data = sample_main, family = binomial)
se_2.3 <- vcovCL(m2.3, cluster = ~ag_id)

# Table 2: main variables only; controls hidden, as in article
table2 <- modelsummary(
  list("Model 2.1" = m2.1, "Model 2.2" = m2.2, "Model 2.3" = m2.3),
  vcov = list(se_2.1, se_2.2, se_2.3),
  coef_map = c("tfrac_incr"          = "Fractionalization increase since 1886",
               "tfrac_incr_post1946" = "Fractionalization increase since 1946",
               "tfrac_incr_pre1946"  = "Fractionalization increase before 1946"),
  gof_map = list(list(raw = "logLik", clean = "Log likelihood", fmt = 3),
                 list(raw = "aic",    clean = "AIC",            fmt = 3),
                 list(raw = "nobs",   clean = "Observations",   fmt = 0)),
  stars = c("*" = 0.05, "**" = 0.01, "***" = 0.001),
  fmt = 3,
  notes = c("Logit models. AG-clustered standard errors in parentheses. All models include the controls in Table 2 and peace-year terms (not shown).",
            "All coefficients, standard errors, and fit statistics match the article's Table 2 to the third decimal."),
  title = "Table 3: Replication of the article's Table 2, 1886 baseline"
)
table2

## Figure 8: mediation of fractionalization effect by secessionist/irredentist claims
## Discrepancies: article describes logit models with Model 1.3's controls but replication code uses probit, omits exclusion and downgrading, and drops years after 2013

# Replication: probit, exclusion and downgrading omitted, years through 2013
sample_med <- subset(sample_main, !is.na(onset_do_flag) & year <= 2013)

# Mediator model: fractionalization increase -> claims
med_model <- glm(allclaim2 ~ tfrac_incr_post1946 + ln_ag_area_sqkm + ag_incidence_flag_lag +
                   rbal + warhist + ln_rgdppc_lag + ln_pop_lag + ln_capdist +
                   colonial_past + ln_state_age + pys + pys2 + pys3,
                 data = sample_med, family = binomial(link = "probit"))

# Outcome model: fractionalization increase and claims -> conflict onset
out_model <- glm(onset_do_flag ~ tfrac_incr_post1946 + allclaim2 + ln_ag_area_sqkm +
                   ag_incidence_flag_lag + rbal + warhist + ln_rgdppc_lag + ln_pop_lag +
                   ln_capdist + colonial_past + ln_state_age + pys + pys2 + pys3,
                 data = sample_med, family = binomial(link = "probit"))

# Seed added so the simulation-based results are reproducible
set.seed(0427)
fig8_rep <- mediate(med_model, out_model,
                    treat = "tfrac_incr_post1946", mediator = "allclaim2",
                    sims = 200, robustSE = TRUE)
summary(fig8_rep)

# Corrected, as described in article: logit, all Model 1.3 controls, all years through 2017
sample_med_c <- subset(sample_main, !is.na(onset_do_flag))

med_model_c <- glm(allclaim2 ~ tfrac_incr_post1946 + ln_ag_area_sqkm + ag_incidence_flag_lag +
                     status_excl + downgraded2 + rbal + warhist + ln_capdist +
                     ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
                     pys + pys2 + pys3,
                   data = sample_med_c, family = binomial(link = "logit"))

out_model_c <- glm(onset_do_flag ~ tfrac_incr_post1946 + allclaim2 + ln_ag_area_sqkm +
                     ag_incidence_flag_lag + status_excl + downgraded2 + rbal + warhist +
                     ln_capdist + ln_rgdppc_lag + ln_pop_lag + colonial_past +
                     ln_state_age + pys + pys2 + pys3,
                   data = sample_med_c, family = binomial(link = "logit"))

set.seed(0427)
fig8_corr <- mediate(med_model_c, out_model_c,
                     treat = "tfrac_incr_post1946", mediator = "allclaim2",
                     sims = 200, robustSE = TRUE)
summary(fig8_corr)

# Estimates and 95% confidence intervals from both versions:
# ACME = effect through claims, ADE = direct effect, plus total effect
med_results <- data.frame(
  version  = rep(c("Replication", "Corrected"), each = 3),
  effect   = rep(c("ACME (via claims)", "ADE (direct)", "Total effect"), times = 2),
  estimate = c(fig8_rep$d.avg, fig8_rep$z.avg, fig8_rep$tau.coef,
               fig8_corr$d.avg, fig8_corr$z.avg, fig8_corr$tau.coef),
  lower    = c(fig8_rep$d.avg.ci[1], fig8_rep$z.avg.ci[1], fig8_rep$tau.ci[1],
               fig8_corr$d.avg.ci[1], fig8_corr$z.avg.ci[1], fig8_corr$tau.ci[1]),
  upper    = c(fig8_rep$d.avg.ci[2], fig8_rep$z.avg.ci[2], fig8_rep$tau.ci[2],
               fig8_corr$d.avg.ci[2], fig8_corr$z.avg.ci[2], fig8_corr$tau.ci[2]))
med_results

png("Final Stuff/replication_figure_8.png", width = 6, height = 8, units = "in", res = 300)

# Plot styles: replication = black, solid, filled circle;
#              corrected   = grey, dashed, open circle
par(mar = c(6.5, 8, 4, 1))
y_pos    <- c(3.15, 2.15, 1.15, 2.85, 1.85, 0.85)
pt_style <- rep(c(16, 21), each = 3)
ln_style <- rep(c(1, 2), each = 3)
ln_color <- rep(c("black", "grey45"), each = 3)

# x-axis extends 5% past the largest upper bound so no interval is cut off
x_max <- max(med_results$upper) * 1.05

plot(med_results$estimate, y_pos, type = "n", xlim = c(-0.01, x_max), ylim = c(0.5, 4.5),
     yaxt = "n", ylab = "",
     xlab = "Change in probability of conflict onset\n(fractionalization increase from 0 to 1)",
     main = "Figure 2: Replication of the article's Figure 8")
segments(med_results$lower, y_pos, med_results$upper, y_pos,
         lty = ln_style, col = ln_color, lwd = 2)
points(med_results$estimate, y_pos, pch = pt_style, col = ln_color, bg = "white", cex = 1.4)
axis(2, at = c(3, 2, 1),
     labels = c("Effect through\nclaims (ACME)", "Direct effect\n(ADE)", "Total effect"),
     las = 1, cex.axis = 0.9)
abline(v = 0, lty = 3, col = "grey40")
legend("top", inset = 0.01,
       c("Replication: probit, exclusion and\ndowngrading omitted, 1946-2013",
         "Corrected: logit, all Model 1.3\ncontrols, 1946-2017"),
       pch = c(16, 21), lty = c(1, 2), lwd = 2, col = c("black", "grey45"), pt.bg = "white",
       pt.cex = 1.4, bty = "o", bg = "white", cex = 0.75, y.intersp = 1.8)
mtext("Points: estimates. Lines: 95% confidence intervals.",
      side = 1, line = 5, cex = 0.8, adj = 0)

dev.off()

## Table 3: linear probability models with AG fixed effects
## Discrepancies: published estimates cannot be reproduced from the replication code; article says only time-varying controls are kept but replication code includes all

# Replication: Model 3.1, all controls
m3.1 <- lm(onset_do_flag ~ tfrac + ln_ag_area_sqkm + ag_incidence_flag_lag +
             status_excl + downgraded2 + rbal + warhist + ln_capdist +
             ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
             pys + pys2 + pys3 + factor(ag_id),   # factor(ag_id) = AG fixed effects
           data = sample_main)
se_3.1 <- vcovCL(m3.1, cluster = ~ag_id)

# Replication: Model 3.2, all controls
m3.2 <- lm(onset_do_flag ~ tfrac_incr_post1946 + ln_ag_area_sqkm + ag_incidence_flag_lag +
             status_excl + downgraded2 + rbal + warhist + ln_capdist +
             ln_rgdppc_lag + ln_pop_lag + colonial_past + ln_state_age +
             pys + pys2 + pys3 + factor(ag_id),
           data = sample_main)
se_3.2 <- vcovCL(m3.2, cluster = ~ag_id)

# Corrected, as described in article: time-invariant controls removed
m3.1c <- lm(onset_do_flag ~ tfrac + ag_incidence_flag_lag +
              status_excl + downgraded2 + rbal + warhist + ln_capdist +
              ln_rgdppc_lag + ln_pop_lag + ln_state_age +
              pys + pys2 + pys3 + factor(ag_id),
            data = sample_main)
se_3.1c <- vcovCL(m3.1c, cluster = ~ag_id)

m3.2c <- lm(onset_do_flag ~ tfrac_incr_post1946 + ag_incidence_flag_lag +
              status_excl + downgraded2 + rbal + warhist + ln_capdist +
              ln_rgdppc_lag + ln_pop_lag + ln_state_age +
              pys + pys2 + pys3 + factor(ag_id),
            data = sample_main)
se_3.2c <- vcovCL(m3.2c, cluster = ~ag_id)

# Published: values printed in article's Table 3, stored so they can appear as table columns;
pub_3.1 <- list(
  tidy   = data.frame(term = "tfrac", estimate = 0.058, std.error = 0.025,
                      p.value = 2 * pt(-abs(0.058 / 0.025), df = 427)),
  glance = data.frame(adj.r.squared = 0.029, nobs = 28554))
class(pub_3.1) <- "modelsummary_list"

pub_3.2 <- list(
  tidy   = data.frame(term = "tfrac_incr_post1946", estimate = 0.067, std.error = 0.026,
                      p.value = 2 * pt(-abs(0.067 / 0.026), df = 427)),
  glance = data.frame(adj.r.squared = 0.030, nobs = 28554))
class(pub_3.2) <- "modelsummary_list"

# Table 3: published, replication, and corrected versions side by side
table3 <- modelsummary(
  list("3.1 published" = pub_3.1, "3.1 replication" = m3.1, "3.1 corrected" = m3.1c,
       "3.2 published" = pub_3.2, "3.2 replication" = m3.2, "3.2 corrected" = m3.2c),
  vcov = list(NULL, se_3.1, se_3.1c, NULL, se_3.2, se_3.2c),   # NULL: SEs already supplied
  coef_map = c("tfrac"               = "Fractionalization",
               "tfrac_incr_post1946" = "Fractionalization increase since 1946"),
  gof_map = list(list(raw = "adj.r.squared", clean = "Adjusted R2",  fmt = 3),
                 list(raw = "nobs",          clean = "Observations", fmt = 0)),
  stars = c("*" = 0.05, "**" = 0.01, "***" = 0.001),
  fmt = 3,
  notes = c("Linear probability models with AG fixed effects. AG-clustered standard errors in parentheses. Controls and peace-year terms included but not shown.",
            "Published: values reported in the article's Table 3. Replication: specification in the authors' replication code.",
            "Corrected: drops AG settlement area and colonial history, which do not vary over time within most groups, as described in the article."),
  title = "Table 4: The article's Table 3, published, replication, and corrected"
)
table3

## Table 5: logit models of civil conflict onset, Murdock's map of Africa
## Reproduces published table exactly
## Data problem: terrain ruggedness takes implausible values for coastal and island groups

# Cross-section: one row per Murdock group
murdock <- read_dta("Cederman, Ruegger, Schvitz Replication/murdock_analysis.dta")

# Ruggedness rescaled to kilometers so coefficient is readable
murdock$elev_sd_km <- murdock$elev_sd / 1000

# Replication: Models 5.1-5.3, country-clustered standard errors
m5.1 <- glm(statebased_os ~ split + pop1880_log + area_sqkm_log + elev_sd_km +
              ln_capdist + french + british,
            data = murdock, family = binomial)
se_5.1 <- vcovCL(m5.1, cluster = ~gwcode)

m5.2 <- glm(statebased_os ~ tfrac + pop1880_log + area_sqkm_log + elev_sd_km +
              ln_capdist + french + british,
            data = murdock, family = binomial)
se_5.2 <- vcovCL(m5.2, cluster = ~gwcode)

m5.3 <- glm(statebased_os ~ tfrac_incr + pop1880_log + area_sqkm_log + elev_sd_km +
              ln_capdist + french + british,
            data = murdock, family = binomial)
se_5.3 <- vcovCL(m5.3, cluster = ~gwcode)

# Corrected for data problem: terrain ruggedness dropped
m5.1c <- glm(statebased_os ~ split + pop1880_log + area_sqkm_log +
               ln_capdist + french + british,
             data = murdock, family = binomial)
se_5.1c <- vcovCL(m5.1c, cluster = ~gwcode)

m5.2c <- glm(statebased_os ~ tfrac + pop1880_log + area_sqkm_log +
               ln_capdist + french + british,
             data = murdock, family = binomial)
se_5.2c <- vcovCL(m5.2c, cluster = ~gwcode)

m5.3c <- glm(statebased_os ~ tfrac_incr + pop1880_log + area_sqkm_log +
               ln_capdist + french + british,
             data = murdock, family = binomial)
se_5.3c <- vcovCL(m5.3c, cluster = ~gwcode)

# Table 5: replication and corrected versions side by side; all controls shown
table5 <- modelsummary(
  list("5.1 replication" = m5.1, "5.1 corrected" = m5.1c,
       "5.2 replication" = m5.2, "5.2 corrected" = m5.2c,
       "5.3 replication" = m5.3, "5.3 corrected" = m5.3c),
  vcov = list(se_5.1, se_5.1c, se_5.2, se_5.2c, se_5.3, se_5.3c),
  coef_map = c("split"         = "Divided group",
               "tfrac"         = "Fractionalization",
               "tfrac_incr"    = "Fractionalization increase since 1886",
               "pop1880_log"   = "Population 1880, log",
               "area_sqkm_log" = "Territory km2, log",
               "elev_sd_km"    = "Terrain ruggedness (SD of elevation, km)",
               "ln_capdist"    = "Distance to capital, log",
               "french"        = "French colony",
               "british"       = "British colony",
               "(Intercept)"   = "Constant"),
  gof_map = list(list(raw = "logLik", clean = "Log likelihood", fmt = 3),
                 list(raw = "aic",    clean = "AIC",            fmt = 3),
                 list(raw = "nobs",   clean = "Observations",   fmt = 0)),
  stars = c("*" = 0.05, "**" = 0.01, "***" = 0.001),
  fmt = 3,
  notes = c("Logit models; one observation per Murdock group. Country-clustered standard errors in parentheses.",
            "Replication columns reproduce the published Table 5 exactly; ruggedness is rescaled from meters to kilometers.",
            "Corrected: drops terrain ruggedness, which takes implausible values for coastal and island groups."),
  title = "Table 5: Replication of the article's Table 5, Murdock's map of Africa"
)
table5

#Summary Table
## Table 1: summary of replication results, one row per result

# Figure 8 cell, from the mediation results
fig8_effect <- "Share mediated 28% (replication) vs. 25% (corrected); total effect 0.054 vs. 0.100"

replication_summary <- data.frame(
  "Article" = c("Table 1",
               "Figure 7",
               "Table 2",
               "Figure 8",
               "Table 3",
               "Table 4",
               "Table 5"),
  "Paper" = c("Table 2", "Figure 1", "Table 3", "Figure 2", "Table 4", "Not shown", "Table 5"),
  "Reproduces?" = c("Exactly",
                    "Exactly",
                    "Exactly",
                    "Approximately (no seed in original)",
                    "No",
                    "Not reproduced",
                    "Exactly"),
  "Discrepancy" = c("Text misreads the signs of GDP and population",
                    "Note says binary controls at modes; code uses means",
                    "None",
                    "Probit not logit; two controls omitted; years after 2013 dropped",
                    "Published estimates and N not produced by the code; text and code disagree on controls",
                    "Code appears unable to run; different sample; peace years omitted",
                    "Ruggedness control has implausible values"),
  "Effect of correction" = c("Not needed",
                             "Predicted probabilities about 15% lower; same shape",
                             "Not needed",
                             "Share mediated 28% (replication) vs. 25% (corrected); total effect 0.054 vs. 0.100",
                             "Code and corrected estimates 18-26% smaller; still significant",
                             "Not assessed",
                             "Results essentially unchanged"),
  check.names = FALSE)

summary_table <- datasummary_df(replication_summary,
                                title = "Table 1: Summary of replication results",
                                notes = "Exactly: tables match published values to the third decimal; figures match the published figure.")
summary_table

tinytable::save_tt(summary_table, "Final Stuff/replication_summary_table.png", overwrite = TRUE)

## Save all replication tables as images
tinytable::save_tt(table1, "Final Stuff/replication_table_1.png", overwrite = TRUE)
tinytable::save_tt(table2, "Final Stuff/replication_table_2.png", overwrite = TRUE)
tinytable::save_tt(table3, "Final Stuff/replication_table_3.png", overwrite = TRUE)
tinytable::save_tt(table5, "Final Stuff/replication_table_5.png", overwrite = TRUE)

## Additional Data
# Aggregate groups ever divided by a border, 1946-2017 (article reports 139)
length(unique(seg$ag_id[which(seg$split == 1)]))

# Share of aggregate groups in which each control never changes over time (Table 3)
mean(tapply(sample_main$ln_ag_area_sqkm, sample_main$ag_id, function(x) length(unique(na.omit(x))) <= 1))
mean(tapply(sample_main$colonial_past,   sample_main$ag_id, function(x) length(unique(na.omit(x))) <= 1))

# Terrain ruggedness (Table 5): maximum, and values for selected groups
max(murdock$elev_sd)
murdock[murdock$name %in% c("IJEBU", "WOLOF", "AMHARA"), c("name", "elev_sd")]

# Murdock groups divided only by slivers of territory (fractionalization below 0.01)
sum(murdock$split == 1)
sum(murdock$split == 1 & murdock$tfrac < 0.01)