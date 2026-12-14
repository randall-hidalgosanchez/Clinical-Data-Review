library(tibble)
library(tidyverse)


# ==========================================
# 1. DATASET DIMENSIONS
# ==========================================

dims_ae <- tibble(dataset = "AE",
                  rows = nrow(ae_work),
                  columns = ncol(ae_work))

dims_dm <- tibble(dataset = "DM",
                  rows = nrow(dm_work),
                  columns = ncol(dm_work))


# ==========================================
# 2. DATASET STRUCTURE
# ==========================================

glimpse(dm_work)
glimpse(ae_work)

# note: some columns should be transformed.


# ==========================================
# 3. VARIABLE NAMES
# ==========================================

names(dm_work)
names(ae_work)


# ==========================================
# 4. DATA QUALITY
# ==========================================

# ------------------------------------------
# 4.1 Missing values
# ------------------------------------------

source("R/utils/missing_summary.R")

# counts missing values and calculates percentage by variable
dm_missing <- missing_summary(dm_work)
ae_missing <- missing_summary(ae_work)

# identify variables with high percentage of missing values
ae_missing |> 
    filter(perc_missing > 20)


# ------------------------------------------
# 4.2 Duplicate records
# ------------------------------------------

# Duplicate AE records
ae_work |> 
    summarise(n_duplicates = sum(duplicated(pick(everything()))))

# Duplicate DM records
dm_work |> 
    summarise(n_duplicates = sum(duplicated(pick(everything()))))

# confirm duplicated records in ae_work
ae_work |> 
    filter(duplicated(ae_work) | duplicated(ae_work, fromLast = TRUE))

# remove duplicated records (after confirmation)
ae_work <- ae_work |> 
    distinct()


# ------------------------------------------
# 4.3 Missing patient identifiers
# ------------------------------------------

ae_work |> 
    summarise(n_missing_patnum = sum(is.na(PATNUM)))

dm_work |> 
    summarise(n_missing_patnum = sum(is.na(PATNUM)))


# ==========================================
# 5. CATEGORICAL VARIABLES
# ==========================================

# define what variables to use for demographics
dm_categorical_vars <- dm_work |>
    select(where(~ is.character(.x) || is.factor(.x))) |>
    select(-any_of(c("STUDY", "PATNUM", "COL_DT", "IC_DT"))) |> 
    names()

# define what variables not to use for adverse events
ae_other_vars <- c("STUDY", "PATNUM", "FOLDER", "FOLDERL", "IT.AETERM",
                   "AELLT", "AEDECOD", "AEHLT", "AEHLGT", "AEBODSYS",
                   "AESOC", "AEDTCOL", "IT.AEENDAT", "IT.AESTDAT")

# define what variables to use for adverse events
ae_categorical_vars <- ae_work |>
    select(where(~ is.character(.x) || is.factor(.x))) |>
    select(-any_of(ae_other_vars)) |> 
    names()

# calculate
source("R/utils/categorical_summary.R")

# it returns amount of rows with each combination of variables
# and the corresponding percentage. For example, Actual_Arm==Placebo
# appears 86 times corresponding to 28.1% of the Actual_Arm values.
# This summary omits NA values.

dm_categories <- categorical_summary(dm_work, "DM", dm_categorical_vars)
ae_categories <- categorical_summary(ae_work, "AE", ae_categorical_vars)


# ==========================================
# 6. NUMERICAL VARIABLES
# ==========================================

# some variables not to include
dm_numeric_exclude <- c("PATNUM", "STUDY")
ae_numeric_exclude <- c("PATNUM", "STUDY")

# only age remains
dm_numeric_vars <- dm_work |>
    select(where(is.numeric)) |>
    select(-any_of(dm_numeric_exclude)) |>
    names()

# check for values out of expected range
dm_work |> 
    filter(IT.AGE < 0 | IT.AGE > 120)

# none of the variables in the adverse event dataset
# is really numerical, they are all codes

# calculate
source("R/utils/numerical_summary.R")

# basic stats for every numerical variable
dm_numerical <- numerical_summary(dm_work, "DM", dm_numeric_vars)


# ==========================================
# 7. DATE VARIABLES
# ==========================================

# ------------------------------------------
# 7.1 Demographics
# ------------------------------------------

dm_work <- dm_work |>
    mutate(COL_DATE = lubridate::mdy(COL_DT),
           IC_DATE = lubridate::mdy(IC_DT))


# ------------------------------------------
# 7.2 Adverse events
# ------------------------------------------

# for adverse events, some records present only year
ae_work <- ae_work |> 
    mutate(AESTDAT = lubridate::mdy(IT.AESTDAT),
           AEENDAT = lubridate::mdy(IT.AEENDAT),
           AESTDAT_YEAR = as.integer(
               dplyr::if_else(
                   stringr::str_detect(IT.AESTDAT, "^\\d{4}$"),
                   IT.AESTDAT,
                   stringr::str_extract(IT.AESTDAT, "\\d{4}$"))),
           AEENDAT_YEAR = lubridate::year(AEENDAT))

# records with missing dates (start AND/OR end)
# this counts as missing dates with only year
ae_work |> 
    summarise(missing_start = sum(is.na(AESTDAT)),
              missing_end = sum(is.na(AEENDAT)))

# range of adverse event data using the year when the event started
range(ae_work$AESTDAT_YEAR, na.rm = TRUE)


# ------------------------------------------
# 7.3 Adverse events per year
# ------------------------------------------

# adverse events per year (start)
ae_yearly <- ae_work |>
    filter(!is.na(AESTDAT_YEAR)) |>
    count(AESTDAT_YEAR, name = "frequency") |>
    mutate(percentage = round(frequency / sum(frequency) * 100, 2)) |>
    arrange(AESTDAT_YEAR)

# adverse events per year (end)
ae_end_yearly <- ae_work |>
    filter(!is.na(AEENDAT_YEAR)) |>
    count(AEENDAT_YEAR, name = "frequency") |>
    mutate(percentage = round(frequency / sum(frequency) * 100, 2)) |>
    arrange(AEENDAT_YEAR)


# ==========================================
# 8. ADVERSE EVENT CHARACTERISTICS
# ==========================================

# severity
ae_sev <- ae_work |> 
    count(IT.AESEV)

# outcomes
ae_out <- ae_work |> 
    count(AEOUTCOME)


# ==========================================
# 9. PATIENT-LEVEL EXPLORATION
# ==========================================

# ------------------------------------------
# 9.1 Number of AE records per patient
# ------------------------------------------

ae_patient <- ae_work |> 
    group_by(PATNUM) |> 
    summarise(n_adverse_events = n(), .groups = "drop")


# ------------------------------------------
# 9.2 Distribution of AE records across patients
# ------------------------------------------

ae_patient |> 
    ggplot(aes(x = n_adverse_events)) +
    geom_bar() +
    labs(x = "Number of adverse events per patient",
         y = "Number of patients",
         title = "Distribution of adverse events across patients")


# ------------------------------------------
# 9.3 Number of patients with at least one AE
# ------------------------------------------

n_distinct(ae_work$PATNUM)


# ==========================================
# 10. RELATIONSHIPS BETWEEN DATASETS
# ==========================================

# ------------------------------------------
# 10.1 Check patient identifiers
# ------------------------------------------

# check that PATNUM is unique in dm_work
dm_work |> 
    count(PATNUM) |> 
    filter(n > 1)

# identify patients in AE who don't have a corresponding DM
anti_join(ae_work, dm_work, by = join_by(PATNUM)) |> 
    distinct(PATNUM)


# ------------------------------------------
# 10.2 Join AE and DM datasets
# ------------------------------------------

join_df <- left_join(ae_work, dm_work, by = join_by(PATNUM),
                     relationship = "many-to-one")


# ------------------------------------------
# 10.3 AE frequency by demographic characteristics
# ------------------------------------------

# adverse events per sex
ae_sex <- join_df |> 
    group_by(IT.SEX) |> 
    summarise(ae_sex = n(), .groups = "drop")

# adverse events by age
ae_age <- join_df |> 
    group_by(IT.AGE) |> 
    summarise(ae_age = n(), .groups = "drop")

# adverse events by age AND sex
ae_sex_age <- join_df |> 
    group_by(IT.SEX, IT.AGE) |> 
    summarise(n = n(), .groups = "drop")
