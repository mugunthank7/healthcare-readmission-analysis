## ----setup, include=FALSE-------------------------------------------------------------------
library(readr)
library(dplyr)
library(janitor)
library(ggplot2)
library(tidyr)
library(forcats)
library(corrplot)

diab_raw <- read_csv("diabetic_data.csv") %>% clean_names()
# And your cleaning pipeline:
# diab_clean <- ...
# diab <- diab_clean

library(knitr)
knitr::opts_chunk$set(
  message = FALSE,
  warning = FALSE,
  max.print = 30
)



## ----setup_data_understanding, message=FALSE, warning=FALSE---------------------------------
library(readr)
library(dplyr)
library(janitor)
library(tibble)
library(knitr)
library(stringr)

diab_raw <- read_csv("diabetic_data.csv") %>%
  clean_names()


## ----peek-----------------------------------------------------------------------------------
head(diab_raw)


## ----metadata-------------------------------------------------------------------------------
dim(diab_raw)
nrow(diab_raw)
ncol(diab_raw)


## ----colnames-------------------------------------------------------------------------------
colnames(diab_raw)


## ----structure------------------------------------------------------------------------------
str(diab_raw)


## ----glimpse--------------------------------------------------------------------------------
glimpse(diab_raw)


## ----missing_values-------------------------------------------------------------------------
question_mark_counts <- sapply(diab_raw, function(x) sum(x == "?", na.rm = TRUE))
question_mark_counts

na_counts <- colSums(is.na(diab_raw))
na_counts


## ----target_variable------------------------------------------------------------------------
table(diab_raw$readmitted)
unique(diab_raw$readmitted)


## ----predictors_summary---------------------------------------------------------------------
summary(select(
  diab_raw,
  time_in_hospital,
  number_inpatient_visits = number_inpatient,
  number_outpatient_visits = number_outpatient,
  number_emergency_visits = number_emergency,
  num_medications = num_medications,
  age,
  diag_1,
  diag_2,
  diag_3,
  race,
  gender,
  payer_code
))


## ----cleaning-setup, message=FALSE, warning=FALSE-------------------------------------------
library(dplyr)
library(stringr)
library(forcats)


## ----convert-na-----------------------------------------------------------------------------
diab_clean <- diab_raw %>%
  mutate(across(where(is.character), ~na_if(.x, "?")))


## ----remove-columns-------------------------------------------------------------------------
diab_clean <- diab_clean %>%
  select(-c(encounter_id, patient_nbr, weight))


## ----age-clean------------------------------------------------------------------------------
# Convert "[30-40)" → 35
diab_clean <- diab_clean %>%
  mutate(age_mid = as.numeric(str_extract(age, "\\d+")) + 5)


## ----readmit-flag---------------------------------------------------------------------------
diab_clean <- diab_clean %>%
  mutate(readmit_30 = ifelse(readmitted == "<30", 1, 0))


## ----race-clean-----------------------------------------------------------------------------
diab_clean <- diab_clean %>%
  mutate(race = fct_explicit_na(race, "Unknown"))


## ----payer-clean----------------------------------------------------------------------------
diab_clean <- diab_clean %>%
  mutate(payer_code = fct_explicit_na(payer_code, "Unknown"))


## ----diag-clean-----------------------------------------------------------------------------
diab_clean <- diab_clean %>%
  mutate(
    diag_1 = fct_explicit_na(diag_1, "Unknown"),
    diag_2 = fct_explicit_na(diag_2, "Unknown"),
    diag_3 = fct_explicit_na(diag_3, "Unknown")
  )


## ----final-diab-----------------------------------------------------------------------------
diab <- diab_clean
glimpse(diab)



## ----groups-setup---------------------------------------------------------------------------
# Create LOS vectors for testing
los_readmit <- diab %>% 
  filter(readmit_30 == 1) %>% 
  pull(time_in_hospital)

los_not <- diab %>% 
  filter(readmit_30 == 0) %>% 
  pull(time_in_hospital)

# Medicare and Private subsets (for CI + prop tests)
medicare <- diab %>% filter(payer_code == "MC")
private  <- diab %>% filter(payer_code == "CM")

# Diagnosis grouping for chi-square + ANOVA
diab_diag <- diab %>%
  mutate(diag1_num = suppressWarnings(as.numeric(diag_1)),
         diag_group = case_when(
           between(diag1_num, 390, 459) | diag1_num == 785 ~ "Circulatory",
           between(diag1_num, 460, 519) ~ "Respiratory",
           between(diag1_num, 520, 579) ~ "Digestive",
           between(diag1_num, 250, 251) ~ "Diabetes",
           between(diag1_num, 800, 999) ~ "Injury",
           TRUE ~ "Other"
         ))

# ANOVA model for later use
anova_model <- aov(time_in_hospital ~ diag_group, data = diab_diag)

# Table for chi-square test
chisq_data <- table(diab_diag$diag_group, diab_diag$readmit_30)


## ----freq-readmission-----------------------------------------------------------------------
table(diab$readmitted)
prop.table(table(diab$readmitted))


## ----freq-readmit30-------------------------------------------------------------------------
table(diab$readmit_30)
prop.table(table(diab$readmit_30))


## ----freq-payer-----------------------------------------------------------------------------
table(diab$payer_code)


## ----age-dist-------------------------------------------------------------------------------
summary(diab$age_mid)


## ----los-by-readmit-------------------------------------------------------------------------
aggregate(time_in_hospital ~ readmitted, data = diab, summary)


## ----viz-setup, message=FALSE, warning=FALSE------------------------------------------------
library(ggplot2)
library(dplyr)
library(tidyr)
library(reshape2)
library(corrplot)


## ----hist-los-------------------------------------------------------------------------------
ggplot(diab, aes(x = time_in_hospital)) +
  geom_histogram(binwidth = 1, fill = "steelblue", color = "white") +
  labs(title = "Histogram of Length of Stay",
       x = "Time in Hospital (days)",
       y = "Count") +
  theme_minimal()


## ----box-los--------------------------------------------------------------------------------
ggplot(diab, aes(x = readmitted, y = time_in_hospital, fill = readmitted)) +
  geom_boxplot() +
  labs(title = "LOS by Readmission Status",
       x = "Readmission Category",
       y = "Length of Stay (days)") +
  theme_minimal()


## ----bar-payer------------------------------------------------------------------------------
diab %>%
  group_by(payer_code) %>%
  summarise(rate = mean(readmit_30)) %>%
  ggplot(aes(x = reorder(payer_code, -rate), y = rate)) +
  geom_col(fill = "darkorange") +
  labs(title = "30-Day Readmission Rate by Payer",
       x = "Payer Type",
       y = "Readmission Rate") +
  theme_minimal() +
  coord_flip()


## ----bar-age--------------------------------------------------------------------------------
diab %>%
  mutate(age_group = cut(age_mid, breaks = c(0,40,60,80,100),
                         labels = c("0–40","40–60","60–80","80+"))) %>%
  group_by(age_group) %>%
  summarise(rate = mean(readmit_30)) %>%
  ggplot(aes(x = age_group, y = rate)) +
  geom_col(fill = "forestgreen") +
  labs(title = "Readmission Rate by Age Group",
       x = "Age Group",
       y = "30-Day Readmission Rate") +
  theme_minimal()


## ----scatter-meds-los-----------------------------------------------------------------------
ggplot(diab, aes(x = num_medications, y = time_in_hospital)) +
  geom_point(alpha = 0.15, color = "purple") +
  geom_smooth(method = "lm", se = FALSE, color = "black") +
  labs(title = "Medications vs Length of Stay",
       x = "Number of Medications",
       y = "LOS (days)") +
  theme_minimal()


## ----qq-los---------------------------------------------------------------------------------
qqnorm(diab$time_in_hospital)
qqline(diab$time_in_hospital, col = "red")


## ----corr-heatmap---------------------------------------------------------------------------
num_vars <- diab %>%
  select(time_in_hospital, num_medications, number_diagnoses, age_mid)

corr_matrix <- cor(num_vars, use = "complete.obs")

corrplot(corr_matrix, method = "color", type = "upper",
         addCoef.col = "black", tl.col = "black",
         tl.srt = 45)


## ----prob-readmit30-------------------------------------------------------------------------
# Probability of 30-day readmission
p_readmit30 <- mean(diab$readmit_30)
p_readmit30


## ----prob-payer-----------------------------------------------------------------------------
p_readmit_payer <- diab %>%
  group_by(payer_code) %>%
  summarise(prob_readmit30 = mean(readmit_30)) %>%
  arrange(desc(prob_readmit30))

p_readmit_payer


## ----prob-age-------------------------------------------------------------------------------
# Create age groups
diab_agegrp <- diab %>%
  mutate(age_group = cut(
    age_mid,
    breaks = c(0, 40, 60, 80, 120),
    labels = c("0–40", "40–60", "60–80", "80+")
  ))

# Conditional probability by age group
p_readmit_age <- diab_agegrp %>%
  group_by(age_group) %>%
  summarise(prob_readmit30 = mean(readmit_30))

p_readmit_age


## ----prob-bayes-----------------------------------------------------------------------------
# Convert diag_1 to numeric safely
diab_diag <- diab %>%
  mutate(diag1_num = suppressWarnings(as.numeric(diag_1)))

# Categorize ICD-9 primary diagnosis into broad groups
diab_diag <- diab_diag %>% mutate(
  diag_group = case_when(
    between(diag1_num, 390, 459) | diag1_num == 785 ~ "Circulatory",
    between(diag1_num, 460, 519) ~ "Respiratory",
    between(diag1_num, 520, 579) ~ "Digestive",
    between(diag1_num, 250, 251) ~ "Diabetes",
    between(diag1_num, 800, 999) ~ "Injury",
    TRUE ~ "Other"
  )
)

# Compute P(diag_group | readmitted <30)
p_diag_given_readmit <- diab_diag %>%
  filter(readmit_30 == 1) %>%
  group_by(diag_group) %>%
  summarise(prob = n() / nrow(.))

p_diag_given_readmit


## ----dist-los-------------------------------------------------------------------------------
hist(diab$time_in_hospital,
     breaks = 20,
     col = "skyblue",
     main = "Distribution of Length of Stay",
     xlab = "Length of Stay (days)",
     ylab = "Frequency")


## ----qq-los-dist----------------------------------------------------------------------------
qqnorm(diab$time_in_hospital)
qqline(diab$time_in_hospital, col = "red")


## ----poisson-check--------------------------------------------------------------------------
mean_proc <- mean(diab$num_procedures)
var_proc  <- var(diab$num_procedures)

mean_proc
var_proc


## ----binom-check----------------------------------------------------------------------------
table(diab$readmit_30)
prop.table(table(diab$readmit_30))


## ----ci-mean-los----------------------------------------------------------------------------
t.test(diab$time_in_hospital, conf.level = 0.95)


## ----ci-prop-readmit------------------------------------------------------------------------
prop.test(
  x = sum(diab$readmit_30),
  n = nrow(diab),
  conf.level = 0.95
)


## ----ci-diff-prop---------------------------------------------------------------------------
# Correct payer codes:
# MC = Medicare
# CM = Private/Commercial

medicare <- diab %>% filter(payer_code == "MC")
private  <- diab %>% filter(payer_code == "CM")

prop.test(
  x = c(sum(medicare$readmit_30), sum(private$readmit_30)),
  n = c(nrow(medicare), nrow(private)),
  alternative = "two.sided",
  correct = TRUE
)


## ----ci-diff-mean-los-----------------------------------------------------------------------
t.test(los_readmit, los_not, conf.level = 0.95)


## ----htest-ttest-los------------------------------------------------------------------------
t.test(los_readmit, los_not)


## ----htest-prop-payer-----------------------------------------------------------------------
prop.test(
  x = c(sum(medicare$readmit_30), sum(private$readmit_30)),
  n = c(nrow(medicare), nrow(private))
)


## ----htest-chisq----------------------------------------------------------------------------
chisq.test(chisq_data)


## ----htest-anova----------------------------------------------------------------------------
summary(anova_model)


## ----htest-tukey----------------------------------------------------------------------------
TukeyHSD(anova_model)


## ----corr-pearson---------------------------------------------------------------------------
cor_pearson <- cor(diab$num_medications, diab$time_in_hospital, method = "pearson")
cor_pearson


## ----corr-spearman--------------------------------------------------------------------------
cor_spearman <- cor(diab$num_medications, diab$time_in_hospital, method = "spearman")
cor_spearman


## ----lm-age---------------------------------------------------------------------------------
lm_age <- lm(time_in_hospital ~ age_mid, data = diab)
summary(lm_age)


## ----lm-residual----------------------------------------------------------------------------
plot(lm_age$fitted.values, lm_age$residuals,
     xlab = "Fitted Values", ylab = "Residuals",
     main = "Residual Plot")
abline(h = 0, col = "red")


## ----lm-qq----------------------------------------------------------------------------------
qqnorm(lm_age$residuals)
qqline(lm_age$residuals, col = "red")


## ----lm-leverage----------------------------------------------------------------------------
plot(hatvalues(lm_age),
     ylab = "Leverage", xlab = "Index",
     main = "Leverage Values")
abline(h = 2 * mean(hatvalues(lm_age)), col = "red")

