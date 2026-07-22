# =============================================================================
# ANALYSE DE DONNEES DE SANTE - CAMEROUN
# De la donnee brute au dashboard final
# Programme de sante publique / Ministere de la Sante
# =============================================================================
# Workflow complet d'un Data Analyst en 10 etapes.
# Le dataset contient VOLONTAIREMENT : valeurs manquantes, doublons,
# fautes de frappe, categories incoherentes, dates incoherentes, valeurs aberrantes.
# =============================================================================

# --- Packages ----------------------------------------------------------------
# install.packages(c("tidyverse","lubridate","janitor","scales","shiny"))
library(tidyverse)   # dplyr, ggplot2, readr, stringr...
library(lubridate)   # gestion des dates
library(janitor)     # nettoyage noms de colonnes / doublons
library(scales)      # formats d'axes


# =============================================================================
# 1. IMPORT
# =============================================================================
# Adapter le chemin vers le fichier telecharge depuis le Google Drive.
raw <- read_csv("dataset_raw.csv", show_col_types = FALSE)


# =============================================================================
# 2. EXPLORATION  (comprendre AVANT d'agir)
# =============================================================================
glimpse(raw)
summary(raw)
dim(raw)                                    # 10 300 lignes x 12 colonnes

# Valeurs manquantes par colonne
raw %>% summarise(across(everything(), ~ sum(is.na(.)))) %>% t()

# Doublons
sum(duplicated(raw))                        # lignes 100% identiques
sum(duplicated(raw$patient_id))             # id patients dupliques

# Categories incoherentes (fautes de frappe)
raw %>% count(region,   sort = TRUE)        # LITTORAL, litoral, SW, Ctr, CENTER...
raw %>% count(gender,   sort = TRUE)        # male, M, Masculin, F, Feminin...

# Valeurs aberrantes
summary(raw$patient_age)                    # min -5, max 222
summary(raw$treatment_cost)                 # min -100, max 50 000


# =============================================================================
# 3. DATA CLEANING  (dirty data -> clean data)
# =============================================================================
clean <- raw %>%

  # 3.1 Doublons : lignes identiques puis patient_id duplique
  distinct() %>%
  distinct(patient_id, .keep_all = TRUE) %>%

  # 3.2 Regions : harmoniser les fautes de frappe
  mutate(region = recode(region,
    "LITTORAL" = "Littoral", "litoral" = "Littoral",
    "SW" = "Sud-Ouest", "sud ouest" = "Sud-Ouest",
    "Ctr" = "Centre", "centre" = "Centre", "CENTER" = "Centre")) %>%

  # 3.3 Genre : harmoniser en Male / Female
  mutate(gender = recode(gender,
    "male" = "Male", "M" = "Male", "Masculin" = "Male",
    "female" = "Female", "F" = "Female", "Feminin" = "Female")) %>%

  # 3.4 Dates : deux formats melanges (YYYY-MM-DD et DD/MM/YYYY)
  mutate(consultation_date = coalesce(
    ymd(consultation_date, quiet = TRUE),
    dmy(consultation_date, quiet = TRUE))) %>%

  # 3.5 Age aberrant : hors [0 ; 120] -> NA
  mutate(patient_age = if_else(patient_age < 0 | patient_age > 120,
                               NA_real_, as.numeric(patient_age))) %>%

  # 3.6 Cout aberrant : negatif ou extreme (> 1000) -> NA
  mutate(treatment_cost = if_else(treatment_cost < 0 | treatment_cost > 1000,
                                  NA_real_, treatment_cost))

# Controles apres nettoyage
nrow(clean)                                 # 10 000 lignes
clean %>% count(region)                     # 10 regions valides du Cameroun
clean %>% count(gender)                     # Female / Male uniquement
clean %>% summarise(across(everything(), ~ sum(is.na(.)))) %>% t()

# NB : on GARDE les NA restants (region, gender, diagnosis, cost, age, assurance).
# En sante publique on n'invente pas une donnee manquante ; on l'exclut au cas
# par cas des analyses concernees (na.rm = TRUE) plutot que d'imputer a l'aveugle.


# =============================================================================
# 4. TRANSFORMATION  (creer de nouvelles variables)
# =============================================================================
clean <- clean %>%
  mutate(
    # Tranches d'age
    age_group = cut(patient_age,
      breaks = c(-Inf, 5, 15, 25, 45, 65, Inf),
      labels = c("0-5", "6-15", "16-25", "26-45", "46-65", "65+")),
    # Composantes temporelles
    month     = floor_date(consultation_date, "month"),
    month_num = month(consultation_date),
    weekday   = wday(consultation_date, label = TRUE, week_start = 1),
    # Indicateur de rupture de stock
    is_stockout = medication_available == "Stockout")


# =============================================================================
# 5. ANALYSE BUSINESS  (repondre aux questions metier)
# =============================================================================

# Q1 - Volume de consultations par region
clean %>% count(region, sort = TRUE)

# Q2 - Pathologies les plus frequentes
clean %>% count(diagnosis, sort = TRUE)

# Q3 - Cout moyen de traitement par diagnostic
clean %>% group_by(diagnosis) %>%
  summarise(cout_moyen = mean(treatment_cost, na.rm = TRUE),
            n = n()) %>%
  arrange(desc(cout_moyen))

# Q4 - Taux de rupture de medicaments (global + par region)
clean %>% summarise(taux_rupture = mean(is_stockout, na.rm = TRUE))
clean %>% group_by(region) %>%
  summarise(taux_rupture = mean(is_stockout, na.rm = TRUE)) %>%
  arrange(desc(taux_rupture))

# Q5 - Couverture assurance
clean %>% count(insurance_status) %>%
  mutate(pct = n / sum(n))

# Q6 - Profil demographique (age x genre)
clean %>% group_by(age_group, gender) %>% summarise(n = n(), .groups = "drop")

# Q7 - Charge financiere totale
clean %>% summarise(cout_total = sum(treatment_cost, na.rm = TRUE),
                    cout_median = median(treatment_cost, na.rm = TRUE))


# =============================================================================
# 6. VISUALISATION  (ggplot2)
# =============================================================================
theme_set(theme_minimal(base_size = 12))

# Consultations par region
clean %>% count(region) %>%
  ggplot(aes(reorder(region, n), n)) +
  geom_col(fill = "#2C7FB8") + coord_flip() +
  labs(title = "Consultations par region", x = NULL, y = "Nombre")

# Top pathologies
clean %>% count(diagnosis) %>%
  ggplot(aes(reorder(diagnosis, n), n)) +
  geom_col(fill = "#41B6C4") + coord_flip() +
  labs(title = "Pathologies les plus frequentes", x = NULL, y = "Nombre")

# Cout moyen par diagnostic
clean %>% group_by(diagnosis) %>%
  summarise(cout = mean(treatment_cost, na.rm = TRUE)) %>%
  ggplot(aes(reorder(diagnosis, cout), cout)) +
  geom_col(fill = "#225EA8") + coord_flip() +
  labs(title = "Cout moyen par diagnostic", x = NULL, y = "Cout moyen ($)")

# Taux de rupture par region
clean %>% group_by(region) %>%
  summarise(taux = mean(is_stockout, na.rm = TRUE)) %>%
  ggplot(aes(reorder(region, taux), taux)) +
  geom_col(fill = "#E31A1C") + coord_flip() +
  scale_y_continuous(labels = percent) +
  labs(title = "Taux de rupture de medicaments par region", x = NULL, y = NULL)

# Evolution mensuelle des consultations
clean %>% count(month) %>%
  ggplot(aes(month, n)) +
  geom_line(color = "#2C7FB8", linewidth = 1) + geom_point() +
  labs(title = "Evolution mensuelle des consultations", x = NULL, y = "Nombre")


# =============================================================================
# 7. STATISTIQUES DESCRIPTIVES
# =============================================================================
clean %>% summarise(
  age_moyen    = mean(patient_age, na.rm = TRUE),
  age_median   = median(patient_age, na.rm = TRUE),
  age_sd       = sd(patient_age, na.rm = TRUE),
  cout_moyen   = mean(treatment_cost, na.rm = TRUE),
  cout_median  = median(treatment_cost, na.rm = TRUE),
  cout_sd      = sd(treatment_cost, na.rm = TRUE))

# Distribution des couts
ggplot(clean, aes(treatment_cost)) +
  geom_histogram(bins = 40, fill = "#2C7FB8") +
  labs(title = "Distribution des couts de traitement", x = "Cout ($)", y = NULL)


# =============================================================================
# 8. DASHBOARD  (Shiny)
# =============================================================================
# Lancer avec : shiny::runApp() ou en copiant ce bloc dans app.R
library(shiny)

ui <- fluidPage(
  titlePanel("Dashboard Sante - Cameroun"),
  sidebarLayout(
    sidebarPanel(
      selectInput("region", "Region :",
                  choices = c("Toutes", sort(unique(na.omit(clean$region)))),
                  selected = "Toutes")),
    mainPanel(
      fluidRow(
        column(6, plotOutput("p_diag")),
        column(6, plotOutput("p_cost"))),
      plotOutput("p_month"))))

server <- function(input, output) {
  data_r <- reactive({
    if (input$region == "Toutes") clean
    else filter(clean, region == input$region)
  })
  output$p_diag <- renderPlot({
    data_r() %>% count(diagnosis) %>%
      ggplot(aes(reorder(diagnosis, n), n)) +
      geom_col(fill = "#41B6C4") + coord_flip() +
      labs(title = "Pathologies", x = NULL, y = NULL)
  })
  output$p_cost <- renderPlot({
    data_r() %>% group_by(diagnosis) %>%
      summarise(c = mean(treatment_cost, na.rm = TRUE)) %>%
      ggplot(aes(reorder(diagnosis, c), c)) +
      geom_col(fill = "#225EA8") + coord_flip() +
      labs(title = "Cout moyen ($)", x = NULL, y = NULL)
  })
  output$p_month <- renderPlot({
    data_r() %>% count(month) %>%
      ggplot(aes(month, n)) + geom_line(color = "#2C7FB8", linewidth = 1) +
      labs(title = "Consultations par mois", x = NULL, y = NULL)
  })
}
# shinyApp(ui, server)


# =============================================================================
# 9. REPORTING
# =============================================================================
# Exporter le dataset propre et un resume pour partage / R Markdown.
write_csv(clean, "consultations_clean.csv")

resume <- clean %>% group_by(region) %>%
  summarise(consultations = n(),
            cout_moyen    = round(mean(treatment_cost, na.rm = TRUE), 2),
            taux_rupture  = round(mean(is_stockout, na.rm = TRUE), 3))
write_csv(resume, "resume_par_region.csv")


# =============================================================================
# 10. RECOMMANDATIONS  (data -> decision)
# =============================================================================
# 1. Ruptures de stock (~18% global, jusqu'a 20% Est/Centre/Sud) :
#    renforcer la chaine d'approvisionnement prioritairement dans ces regions.
# 2. Faible couverture assurance (~65% non assures) :
#    cibler les campagnes d'enrolement, surtout pour les pathologies couteuses
#    (Diabete, Tuberculose, Hypertension).
# 3. Qualite des donnees a la source : imposer des listes deroulantes (region,
#    genre, diagnostic) et un format de date unique pour eviter les erreurs.
# 4. Maladies transmissibles (Paludisme, Typhoide, Diarrhee, Tuberculose)
#    restent tres frequentes : maintenir prevention et depistage.
# =============================================================================
