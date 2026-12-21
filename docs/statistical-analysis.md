# Healthcare Readmission Analysis  
Hospital Readmission and Length of Stay Analysis in Diabetic Patients

This repository presents an in-depth statistical analysis of hospital readmission patterns and length of stay (LOS) among diabetic patients using real-world inpatient encounter data from U.S. hospitals.

The analysis builds on probability and statistical inference concepts and has been independently refined, extended, and documented as a portfolio-quality project. The goal is to understand how demographic, clinical, and administrative factors influence 30-day readmission risk and hospital utilization.

---

## Project Motivation

Hospital readmissions are a critical indicator of healthcare quality and system efficiency. For chronic conditions such as diabetes, early readmissions often reflect disease severity, treatment complexity, and gaps in post-discharge care.

This project aims to:
- Estimate the probability of 30-day readmission
- Compare length of stay across patient subgroups
- Identify statistically significant differences using confidence intervals and hypothesis tests
- Examine relationships between LOS and clinical complexity
- Validate assumptions using regression diagnostics and residual analysis

---

## Data Description

The analysis uses a diabetic patient hospital encounter dataset consisting of over 100,000 inpatient encounters collected across multiple hospitals in the United States. Each row represents a single hospital stay, and repeat encounters from the same patient are possible.

Key variables include:
- 30-day readmission status
- Length of hospital stay (LOS)
- Patient age groups
- Number of medications administered
- Payer type
- Diagnosis and clinical indicators

All preprocessing, cleaning, and feature transformations are fully documented in the accompanying R script and RMarkdown file.

---

## Exploratory Data Analysis

### Length of Stay Distribution

The distribution of LOS is strongly right-skewed, with most hospitalizations lasting between 2 and 6 days and a long tail of extended stays. This skewness motivates the use of large-sample inference methods rather than strict normality assumptions.

![Distribution of length of stay](../plots/Distribution%20of%20length%20of%20stay.png)

![Histogram of length of stay](../plots/histogram%20of%20length%20of%20stay.png)

---

### LOS and Readmission Status

Patients who are readmitted within 30 days tend to have a higher median length of stay during their initial admission. This suggests that higher severity or complications during the first hospitalization may increase early readmission risk.

![LOS by Readmission Status](../plots/LOS%20by%20Readmission%20Status.png)

---

### Payer Type and Readmission

Readmission rates vary meaningfully across payer categories. Medicare and government-associated payers exhibit higher readmission probabilities compared to commercial payers, reflecting differences in age, comorbidities, and access to post-discharge support.

![30 Day Readmission Rate by Payer](../plots/30%20Day%20Readmission%20Rate%20by%20Payer.png)

---

### Correlation Analysis

Correlation analysis reveals a moderate positive association between LOS and the number of medications, as well as between LOS and the number of diagnoses. Age alone shows only a weak correlation with LOS.

![Correlation Heatmap](../plots/Correlation%20Heatmap.png)

![Medications vs Length of Stay](../plots/Medications%20vs%20Length%20of%20Stay.png)

---

## Statistical Modeling and Diagnostics

A simple linear regression model was used to study how LOS varies with age. While the regression slope is statistically significant due to the large sample size, the overall model fit is weak, indicating that age alone explains only a small fraction of LOS variability.

Regression diagnostics were used to validate assumptions and identify influential observations.

![Regression Residuals](../plots/Regression-%20residual.png)

![Q-Q Plot of Residuals](../plots/qq%20of%20residuals.png)

![Normal Q-Q Plot](../plots/Normal%20Q-Q%20Plot.png)

![Normal Q-Q Plot 2](../plots/Normal%20Q-Q%20Plot%202.png)

![Leverage Plot Influential Points](../plots/leverage%20plot%20influential%20points.png)

---

## Key Results

- Approximately 11% of diabetic hospital encounters result in a 30-day readmission
- Readmitted patients stay, on average, about 0.4 days longer during their initial admission
- Medicare patients have a statistically higher readmission probability than private payer patients
- Medication burden and diagnostic complexity are moderately associated with longer LOS
- Age alone is a weak predictor of LOS, highlighting the importance of clinical complexity

---

## Reproducibility

The full analysis pipeline is implemented in R.  
To reproduce the results:

1. Open `diabetics-readmission-analysis.Rmd`
2. Ensure required R packages are installed
3. Knit the RMarkdown file to regenerate the report and plots

A compiled PDF version of the report is included as `report.pdf`.

---

## Notes

This project was originally inspired by academic coursework but has been independently improved, extended, and reorganized for clarity, reproducibility, and professional presentation.

---

## References

- UCI Machine Learning Repository: Diabetes 130-US hospitals dataset  
- EDS 6333 Probability and Statistics for Engineers  
- Shang et al. (2021), BMC Medical Informatics and Decision Making  
- Rubin et al. (2023), Journal of Clinical Medicine  
