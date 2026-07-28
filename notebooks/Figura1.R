# install.packages("giscoR")
# install.packages("viridis")
# install.packages("hrbrthemes")
# install.packages("writexl")
# install.packages("tidyverse")
# install.packages("camcorder")
# install.packages("MetBrewer")
# install.packages("janitor")
# install.packages("dplyr")

## packages
library(dplyr)
library(tidyverse)
library(camcorder)
library(MetBrewer)
library(patchwork)

library(systemfonts)
library(ggtext)
library(ggsci)
library(pdftools)

# The theme below asks for "Roboto Condensed" and "Roboto Black" by literal
# family name. Google's current Roboto build tags the 900-weight file with a
# preferred/typographic family of "Roboto" (weight 900), so OS-level font
# matching resolves "Roboto Black" to a fallback instead of that file. "Roboto
# Condensed" resolves fine on its own once installed, so only "Roboto Black"
# needs an explicit registration -- pointing at the TTF bundled in this repo
# keeps that one resolvable even on a machine where it isn't OS-installed.
if (!("Roboto Black" %in% systemfonts::registry_fonts()$family)) {
  systemfonts::register_font(
    name  = "Roboto Black",
    plain = "pypsa_sa/notebooks/fonts/Roboto-Black.ttf"
  )
}

library(viridis)
library(writexl)
# libraries
libs <- c(
  "tidyverse", "sf", "giscoR", "grid", "classInt","readxl"
)

# install missing libraries
installed_libs <- libs %in% rownames(
  installed.packages()
)

if (any (installed_libs == F)){
  install.packages(libs[!installed_libs])
}

library(readxl)
# load libraries
invisible(lapply(libs, library, character.only = T))
###########################################################################################################
# Fuente> https://www.climatewatchdata.org/data-explorer/historical-emissions?historical-emissions-data-sources=climate-watch&historical-emissions-end_year=2023&historical-emissions-gases=all-ghg&historical-emissions-regions=ARG%2CBOL%2CBRA%2CCHL%2CCOL%2CECU%2CPRY%2CPER%2CSUR%2CURY%2CVEN%2CGUY&historical-emissions-sectors=agriculture%2Cbuilding%2Cbunker-fuels%2Celectricity-heat%2Cenergy%2Cfugitive-emissions%2Cindustrial-processes%2Cland-use-land-use-change-and-forestry%2Cmanufacturing-construction%2Cother-fuel-combustion%2Ctransportation%2Cwaste&historical-emissions-start_year=2023&page=1
###########################################################################################################
#MtCO2e
GHG_World_sectors_SA <- read_xlsx("pypsa_sa/data/processed/GHG_World_sectors_SA.xlsx", sheet = "2023")

GHG_World_sectors_SA <-GHG_World_sectors_SA%>%
  rename("Country" = "Country/Region")%>%
  select("Country","Subsector","Anio","value")%>%
  # Abbreviate the longest category so it stops crowding the x-axis labels
  # (legend and bars both inherit this via the Subsector column).
  mutate(
    Subsector = recode(
      Subsector,
      "Land Use, Land-Use Change and Forestry" = "LULUCF",
      "Manufacturing/Construction" = "Mfg./Const.",
      "Other Fuel Combustion" = "Other Fuel Comb.",
      "Electricity/Heat" = "Elec./Heat",
      "Industrial Processes" = "Ind. Processes",
      "Bunker Fuels" = "Bunker Fuels",
      "Fugitive Emissions" = "Fugitive Emiss.",
      "Transportation" = "Transport.",

    )
  )
GHG_World_sectors_SA$Anio <- round(as.numeric(gsub(",", "", as.character(GHG_World_sectors_SA$Anio))),0)
GHG_World_sectors_SA$value <- round(as.numeric(gsub(",", "", as.character(GHG_World_sectors_SA$value))),0)

GHG_World_sectors_SA_sub <- GHG_World_sectors_SA %>%
  filter(Anio == 2023)%>% 
  group_by(Subsector, Anio) %>% 
  summarize(total_value = sum(value, na.rm = TRUE))%>% 
  ungroup()

GHG_World_sectors_SA_sub2 <- GHG_World_sectors_SA_sub %>%
  group_by(Anio) %>%
  mutate(total_value_country = sum(total_value)) %>%
  mutate(perc = (total_value / total_value_country)*100) %>%
  ungroup()%>%
  arrange(-total_value) %>%
  mutate(Subsector = factor(Subsector, levels = unique(Subsector))) %>%
  mutate(Subsector = fct_reorder(Subsector, -total_value),
         rank = row_number())




# Number of bars on the x-axis: one per Subsector actually present in the
# data. Originally hardcoded to 11 (10 subsectors + a "SUM" summary bar);
# the SUM bar and its stacked percentage labels were dropped per your call
# (percentages now sit on each sector's own bar instead), so this is simply
# the sector count, and the palette below needs exactly that many colors
# (no color is wasted on a "SUM" slot anymore).
n_cat <- nrow(GHG_World_sectors_SA_sub2)

colores_subsector <- colorRampPalette(c("#061B24",
                       "#003f5c",
                       "#2f4b7c",
                       "#665191",
                       "#a05195",
                       "#d45087",
                       "#f95d6a",
                       "#ff4500",
                       "#ff7c43",
                       "#ffa600",
                       "#F0E660"))(n_cat)


k_plot_div <- function( pos = .6, annotation) {
  df <- GHG_World_sectors_SA_sub%>%
    group_by(Subsector) %>%
    summarize(total_value = sum(total_value, na.rm = TRUE)) %>%
    mutate(total_value_country = sum(total_value)) %>%
    group_by(Subsector) %>%
    mutate(perc = total_value / total_value_country) %>%
    ungroup() %>%
    mutate(
      # Value and % contribution now share one label sitting on each sector's
      # own bar (two lines) -- this is what used to be split between the
      # per-bar value label and the separate "SUM" stacked bar off to the
      # side; the unit (MtCO2e) is stated once in the caption, not repeated
      # per bar (see the case_when note that used to live here).
      employ_lab = case_when(
        total_value > 1000000 ~ paste0(format(total_value / 1000000, big.mark = ",", digits = 1, trim = TRUE), "M"),
        total_value > 1000 ~ paste0(format(total_value / 1000, big.mark = ",", trim = TRUE), "K"),
        TRUE ~ format(total_value, big.mark = ",", trim = TRUE)
      ),
      employ_stand = total_value / max(total_value)
    ) %>%
    left_join(GHG_World_sectors_SA_sub2 %>% dplyr::select(Subsector, rank)) %>%
    arrange(rank) %>%
    mutate(
      lag = lag(perc),
      end = cumsum(perc),
      end = if_else(!is.na(lag), end, perc),
      start = end - perc,
      pct_lab = scales::percent(perc, accuracy = .1),
      bar_lab = paste0(employ_lab, "\n", pct_lab)
    ) %>%
    mutate(
      Subsector = factor(Subsector, levels = GHG_World_sectors_SA_sub2$Subsector),
      Subsector_lab = str_wrap(Subsector, 10)
      )

  lab <- tibble(x = n_cat * .6, y = pos, text = annotation)

  g <- ggplot(df, aes(rank, employ_stand)) +
    geom_rect(
      data = tibble(a = c(.6, Inf), b = c(-Inf, n_cat + .5), c = -Inf, d = Inf),
      aes(xmin = a, xmax = b, ymin = c, ymax = d),
      stat = "unique", inherit.aes = FALSE,
      fill = "white", color = NA
    ) +
    ## bars total
    geom_col(width = .8, fill = "grey85") +
    ## colored waterfall bars
    geom_rect(
      aes(xmin = rank - .393, xmax = rank + .393,
          ymin = start, ymax = end, fill = Subsector,
          color = Subsector), size = .4
    ) +
    ## connections waterfall bars (none needed after the last bar -- there's
    ## no further bar, real or SUM, for it to point to)
    geom_linerange(
      data = df %>% filter(rank < n_cat),
      aes(xmin = rank + .408, xmax = rank + .6, y = end),
      size = .4, color = "grey25", linetype = "22"
    ) +
    ## label on each bar: value + its % contribution, together. Offset away
    ## from zero in whichever direction the bar goes (a negative sector, e.g.
    ## LULUCF for the top-emitters bloc, dips below zero -- nudging "up" by a
    ## fixed amount would push its label back toward the axis instead of
    ## clear of the bar).
    geom_text(
      aes(y = employ_stand + sign(employ_stand) * .045, label = bar_lab),
      family = "Roboto Condensed",
      size = 3.2,
      lineheight = .9,
      hjust = .5,
      color = "grey25",
    )  +
    coord_cartesian(clip = "off") +
    scale_x_continuous(expand = c(0, 0),
                       limits = c(.45, n_cat + .55), breaks = 1:n_cat,
                       labels = unique(df$Subsector_lab)) +
    # Lower bound left NA (not hard-coded to 0): the PE chart has a negative
    # sector (LULUCF, a net sink for this bloc) that a hard 0 floor would
    # silently clip out of the grey total bar and its label.
    scale_y_continuous(breaks = 0:5/5, limits = c(NA, 1.18)) +
    scale_fill_manual(values = colores_subsector) +
    scale_color_manual(values = colores_subsector) +
    theme_minimal() +
    theme(axis.title.y = element_blank(),
          axis.text.y = element_blank(),
          axis.title.x = element_blank(),
          axis.text.x = element_text(size = 11),
          #axis.text.y = element_text(size = 11),
          panel.grid.minor.y =  element_blank() ,
          panel.grid.major.x=  element_blank(),
          panel.grid.minor.x=  element_blank(),
          panel.grid.major.y =  element_blank(),
          legend.text = element_text(size = 11),
          plot.title = ggtext::element_textbox_simple( 
        family = "Roboto Black", face = "bold", size = 20,
        color = "grey25", box.color = "transparent", fill = "white", linetype = 1,
        r = grid::unit(3, "pt"), padding = margin(14, 10, 10, 17))
      )
    
  
  if (!is.na(annotation)) {
    g <- g +
      ## annotation box
      ggtext::geom_textbox(
        data = lab, aes(x = x, y = y, label = text),
        inherit.aes = FALSE,
        family = "Roboto Condensed", size = 6,
        color = "grey25", lineheight = 1.25,
        box.color = "grey85", width = unit(6.45, "inch"),
        box.padding = unit(c(10, 10, 10, 10), "pt")
      )
  }
  
  return(g)
}

k1 <- k_plot_div( annotation = NA) +
  labs(title = "Greenhouse gas emissions by sector\nSouth America (2023)",
       subtitle = "Values in MtCO₂e · 2023 only, not cumulative across years",
       fill = "Sector",
       color = "Sector",
       caption = "Countries: Argentina, Bolivia, Brazil, Chile, Colombia, Ecuador,\nGuyana, Paraguay, Peru, Suriname, Uruguay, Venezuela") +
  theme(plot.margin = margin(25, 25, 10, 25),
        plot.subtitle = element_text(size = 12, color = "grey35", margin = margin(t = 4, b = 10)),
        plot.caption = element_text(size = 9, color = "grey45", margin = margin(t = 20, b = 5)),
        # Legend moved inside the panel, into the empty space above the
        # shorter bars on the right, so it stops eating a whole extra column
        # of figure width -- that freed-up width goes to the panel itself
        # (see the wider ggsave() below) instead of an external legend strip.
        legend.position = "inside",
        legend.position.inside = c(0.8, 0.56),
        legend.background = element_rect(fill = alpha("white", 0.75), color = "grey85", linewidth = 0.3),
        legend.key = element_rect(fill = NA))

## Auto-print for an interactive preview only: under Rscript, interactive()
## is FALSE and printing here would open the default *non-interactive*
## graphics device (base `pdf()`), which does not understand the custom
## system font families used above and errors with "invalid font type".
## ggsave() below uses ragg (systemfonts-aware) regardless, so the actual
## output file does not depend on this preview.
if (interactive()) k1

ggsave("GHG_World_sectors_SA.png", width = 18, height = 8, dpi = 350,bg = "transparent", path ="pypsa_sa/output/figures")
#-----------------------------------------------------------------------------------------------

###########################################################################################################
# Fuente> https://www.climatewatchdata.org/data-explorer/historical-emissions?historical-emissions-data-sources=climate-watch&historical-emissions-end_year=2023&historical-emissions-gases=all-ghg&historical-emissions-start_year=2023&page=1
# (Top global emitters, 2023 -- summed TOGETHER and broken down by sector, so
# the sector mix of the biggest emitters can be compared directly against
# the South America sector mix in k1. This is not a per-country ranking.)
###########################################################################################################
#MtCO2e
GHG_World_sectors_PE <- read_excel(
  "pypsa_sa/data/processed/GHG_World_Sector_PE.xlsx",
  sheet = "2023"
)

# This export has a "Country" column already (plus a duplicate
# "Country/Region" and a duplicated "iso" column, from pasting together two
# Climate Watch queries) -- unlike the South America file, so no rename is
# needed, and renaming "Country/Region" -> "Country" would collide with the
# column that already exists.
#
# Data-quality issue found when inspecting this file: it lists
# "European Union (27)" as a bloc (564,899 MtCO2e) AND all 27 EU member
# states individually (summing to ~508,173 MtCO2e) -- the same emissions
# counted twice. Because this chart sums ACROSS emitters within each sector,
# keeping both would inflate every sector's total by the EU's share twice.
# Per your call: keep the EU-27 bloc as one entity and drop the member rows.
eu_member_states <- c("Germany","Italy","Poland","France","Spain","Netherlands",
                      "Czech Republic","Belgium","Romania","Austria","Greece",
                      "Hungary","Portugal","Sweden","Bulgaria","Finland",
                      "Ireland","Slovakia","Denmark","Croatia","Slovenia",
                      "Lithuania","Estonia","Malta","Luxembourg","Latvia",
                      "Cyprus")

GHG_World_sectors_PE <- GHG_World_sectors_PE %>%
  select("Country","Subsector","Anio","value") %>%
  filter(!Country %in% eu_member_states) %>%
  # Same abbreviations as the South America chart, so the two charts' x-axis
  # labels and legend line up for a direct side-by-side comparison.
  mutate(
    Subsector = recode(
      Subsector,
      "Land Use, Land-Use Change and Forestry" = "LULUCF",
      "Manufacturing/Construction" = "Mfg./Const.",
      "Other Fuel Combustion" = "Other Fuel Comb.",
      "Electricity/Heat" = "Elec./Heat",
      "Industrial Processes" = "Ind. Processes",
      "Fugitive Emissions" = "Fugitive Emiss.",
      "Transportation" = "Transport."
    )
  )
GHG_World_sectors_PE$Anio <- round(as.numeric(gsub(",", "", as.character(GHG_World_sectors_PE$Anio))),0)
GHG_World_sectors_PE$value <- round(as.numeric(gsub(",", "", as.character(GHG_World_sectors_PE$value))),0)

# Brazil dropped: it's already shown on its own in the South America chart
# (k1), so keeping it here would double-present the same country's emissions
# across both charts. Restricting to the top 5 emitters by total value
# (China, US, India, EU-27, Russia) achieves the same exclusion on its own --
# Brazil ranks 8th -- but it's filtered explicitly too so the intent doesn't
# depend on happening to fall outside whatever N is chosen later.
top5_countries <- GHG_World_sectors_PE %>%
  filter(Anio == 2023, Country != "Brazil") %>%
  group_by(Country) %>%
  summarize(total_value = sum(value, na.rm = TRUE)) %>%
  slice_max(total_value, n = 5) %>%
  pull(Country)

# Sum ACROSS the top 5 emitters (China, US, India, EU-27, Russia) within each
# sector -- one sector breakdown for "the biggest emitters" as a bloc, on the
# same category axis (Subsector) as the South America chart above.
GHG_World_sectors_PE_sub <- GHG_World_sectors_PE %>%
  filter(Anio == 2023, Country %in% top5_countries)%>%
  group_by(Subsector, Anio) %>%
  summarize(total_value = sum(value, na.rm = TRUE))%>%
  ungroup()

GHG_World_sectors_PE_sub2 <- GHG_World_sectors_PE_sub %>%
  group_by(Anio) %>%
  mutate(total_value_country = sum(total_value)) %>%
  mutate(perc = (total_value / total_value_country)*100) %>%
  ungroup()%>%
  arrange(-total_value) %>%
  mutate(Subsector = factor(Subsector, levels = unique(Subsector))) %>%
  mutate(Subsector = fct_reorder(Subsector, -total_value),
         rank = row_number())

# Named distinctly from the sector chart's n_cat/colores_subsector/
# k_plot_div (k1's globals) so both charts stay safe to keep around at once
# (e.g. to combine with patchwork) instead of one silently overwriting the
# other -- harmless here only because k1 was already built and saved above.
# No "SUM" bar here either (see k1's comment) -- just the real sector count.
n_cat_pe <- nrow(GHG_World_sectors_PE_sub2)

colores_subsector_pe <- colorRampPalette(c("#061B24",
                       "#003f5c",
                       "#2f4b7c",
                       "#665191",
                       "#a05195",
                       "#d45087",
                       "#f95d6a",
                       "#ff4500",
                       "#ff7c43",
                       "#ffa600",
                       "#F0E660"))(n_cat_pe)


k_plot_div_pe <- function( pos = .6, annotation) {
  df <- GHG_World_sectors_PE_sub%>%
    group_by(Subsector) %>%
    summarize(total_value = sum(total_value, na.rm = TRUE)) %>%
    mutate(total_value_country = sum(total_value)) %>%
    group_by(Subsector) %>%
    mutate(perc = total_value / total_value_country) %>%
    ungroup() %>%
    mutate(
      # Value and % contribution now share one label sitting on each sector's
      # own bar (two lines), same treatment as the SA chart above.
      employ_lab = case_when(
        total_value > 1000000 ~ paste0(format(total_value / 1000000, big.mark = ",", digits = 1, trim = TRUE), "M"),
        total_value > 1000 ~ paste0(format(total_value / 1000, big.mark = ",", trim = TRUE), "K"),
        TRUE ~ format(total_value, big.mark = ",", trim = TRUE)
      ),
      employ_stand = total_value / max(total_value)
    ) %>%
    left_join(GHG_World_sectors_PE_sub2 %>% dplyr::select(Subsector, rank)) %>%
    arrange(rank) %>%
    mutate(
      lag = lag(perc),
      end = cumsum(perc),
      end = if_else(!is.na(lag), end, perc),
      start = end - perc,
      pct_lab = scales::percent(perc, accuracy = .1),
      bar_lab = paste0(employ_lab, "\n", pct_lab)
    ) %>%
    mutate(
      Subsector = factor(Subsector, levels = GHG_World_sectors_PE_sub2$Subsector),
      Subsector_lab = str_wrap(Subsector, 10)
      )

  lab <- tibble(x = n_cat_pe * .6, y = pos, text = annotation)

  g <- ggplot(df, aes(rank, employ_stand)) +
    geom_rect(
      data = tibble(a = c(.6, Inf), b = c(-Inf, n_cat_pe + .5), c = -Inf, d = Inf),
      aes(xmin = a, xmax = b, ymin = c, ymax = d),
      stat = "unique", inherit.aes = FALSE,
      fill = "white", color = NA
    ) +
    ## bars total
    geom_col(width = .8, fill = "grey85") +
    ## colored waterfall bars
    geom_rect(
      aes(xmin = rank - .393, xmax = rank + .393,
          ymin = start, ymax = end, fill = Subsector,
          color = Subsector), size = .4
    ) +
    ## connections waterfall bars (none needed after the last bar)
    geom_linerange(
      data = df %>% filter(rank < n_cat_pe),
      aes(xmin = rank + .408, xmax = rank + .6, y = end),
      size = .4, color = "grey25", linetype = "22"
    ) +
    ## label on each bar: value + its % contribution, together. Offset away
    ## from zero in whichever direction the bar goes (a negative sector, e.g.
    ## LULUCF for the top-emitters bloc, dips below zero -- nudging "up" by a
    ## fixed amount would push its label back toward the axis instead of
    ## clear of the bar).
    geom_text(
      aes(y = employ_stand + sign(employ_stand) * .045, label = bar_lab),
      family = "Roboto Condensed",
      size = 3.2,
      lineheight = .9,
      hjust = .5,
      color = "grey25",
    )  +
    coord_cartesian(clip = "off") +
    scale_x_continuous(expand = c(0, 0),
                       limits = c(.45, n_cat_pe + .55), breaks = 1:n_cat_pe,
                       labels = unique(df$Subsector_lab)) +
    # Lower bound left NA (not hard-coded to 0): the PE chart has a negative
    # sector (LULUCF, a net sink for this bloc) that a hard 0 floor would
    # silently clip out of the grey total bar and its label.
    scale_y_continuous(breaks = 0:5/5, limits = c(NA, 1.18)) +
    scale_fill_manual(values = colores_subsector_pe) +
    scale_color_manual(values = colores_subsector_pe) +
    theme_minimal() +
    theme(axis.title.y = element_blank(),
          axis.text.y = element_blank(),
          axis.title.x = element_blank(),
          axis.text.x = element_text(size = 11),
          #axis.text.y = element_text(size = 11),
          panel.grid.minor.y =  element_blank() ,
          panel.grid.major.x=  element_blank(),
          panel.grid.minor.x=  element_blank(),
          panel.grid.major.y =  element_blank(),
          legend.text = element_text(size = 11),
          plot.title = ggtext::element_textbox_simple(
        family = "Roboto Black", face = "bold", size = 20,
        color = "grey25", box.color = "transparent", fill = "white", linetype = 1,
        r = grid::unit(3, "pt"), padding = margin(14, 10, 10, 17))
      )


  if (!is.na(annotation)) {
    g <- g +
      ## annotation box
      ggtext::geom_textbox(
        data = lab, aes(x = x, y = y, label = text),
        inherit.aes = FALSE,
        family = "Roboto Condensed", size = 6,
        color = "grey25", lineheight = 1.25,
        box.color = "grey85", width = unit(6.45, "inch"),
        box.padding = unit(c(10, 10, 10, 10), "pt")
      )
  }

  return(g)
}

k2 <- k_plot_div_pe( annotation = NA) +
  labs(title = "Greenhouse gas emissions by sector\nTop 5 global emitters (2023)",
       subtitle = "Values in MtCO₂e · 2023 only, not cumulative across years",
       fill = "Sector",
       color = "Sector",
       caption = "Countries: China, United States, India, European Union (27), Russia\n(Brazil excluded here -- see the South America chart)") +
  theme(plot.margin = margin(25, 25, 10, 25),
        plot.subtitle = element_text(size = 12, color = "grey35", margin = margin(t = 4, b = 10)),
        plot.caption = element_text(size = 9, color = "grey45", margin = margin(t = 20, b = 5)),
        # Same legend-inside treatment as k1 (see comment there).
        legend.position = "inside",
        legend.position.inside = c(0.8, 0.56),
        legend.background = element_rect(fill = alpha("white", 0.75), color = "grey85", linewidth = 0.3),
        legend.key = element_rect(fill = NA))

## Auto-print for an interactive preview only: under Rscript, interactive()
## is FALSE and printing here would open the default *non-interactive*
## graphics device (base `pdf()`), which does not understand the custom
## system font families used above and errors with "invalid font type".
## ggsave() below uses ragg (systemfonts-aware) regardless, so the actual
## output file does not depend on this preview.
if (interactive()) k2

ggsave("GHG_World_sectors_PE.png", width = 18, height = 10, dpi = 350,bg = "transparent", path ="pypsa_sa/output/figures")
#-----------------------------------------------------------------------------------------------

###########################################################################################################
# Combined figure: both panels stacked in ONE file with ONE shared legend.
# A different design from k1/k2 above (value stays on the total/grey bar,
# % moves onto its own coloured segment in bold, bigger type throughout,
# legend back on the side) -- built fresh here, reusing the already-computed
# *_sub / *_sub2 tables, so k1, k2, and the two individual PNGs they already
# saved above are untouched.
###########################################################################################################

# One shared colour-per-sector mapping, not the per-chart rank-based palette
# k1/k2 use (there, the same sector can land on a different color in each
# chart because it ranks differently by size). Both charts share the same 12
# Subsector categories, so a single name -> color lookup keeps a sector the
# same colour in both panels, which is what lets patchwork collect the two
# legends into one. Anchored to the South America chart's own magnitude
# order since it's the reference panel.
combo_sectors <- as.character(GHG_World_sectors_SA_sub2$Subsector)
combo_palette <- setNames(
  colorRampPalette(c("#061B24","#003f5c","#2f4b7c","#665191","#a05195",
                      "#d45087","#f95d6a","#ff4500","#ff7c43","#ffa600",
                      "#F0E660"))(length(combo_sectors)),
  combo_sectors
)

k_plot_combo <- function(sub_data, sub2_data, title_text) {
  n <- nrow(sub2_data)
  df <- sub_data %>%
    group_by(Subsector) %>%
    summarize(total_value = sum(total_value, na.rm = TRUE)) %>%
    mutate(total_value_country = sum(total_value)) %>%
    group_by(Subsector) %>%
    mutate(perc = total_value / total_value_country) %>%
    ungroup() %>%
    mutate(
      employ_lab = case_when(
        abs(total_value) >= 1e6 ~ paste0(
          scales::label_number(accuracy = 0.1, big.mark = ",")(total_value / 1e6),
          "M"
        ),
        abs(total_value) >= 1e3 ~ paste0(
          scales::label_number(accuracy = 0.1, big.mark = ",")(total_value / 1e3),
          "K"
        ),
        TRUE ~ scales::label_number(accuracy = 0.1, big.mark = ",")(total_value)
      ),
      employ_stand = total_value / max(total_value)
    ) %>%
    left_join(sub2_data %>% dplyr::select(Subsector, rank), by = "Subsector") %>%
    arrange(rank) %>%
    mutate(
      lag = lag(perc),
      end = cumsum(perc),
      end = if_else(!is.na(lag), end, perc),
      start = end - perc,
      pct_lab = scales::percent(perc, accuracy = .1)
    ) %>%
    mutate(
      # Levels set to the shared canonical order (combo_sectors), not this
      # panel's own magnitude order (sub2_data$Subsector) -- x position still
      # follows `rank` (each panel's own order) regardless of factor levels,
      # but the fill/color scale needs identical levels in both panels for
      # patchwork's guides="collect" to recognize them as the same scale and
      # merge into one legend instead of keeping two.
      Subsector = factor(Subsector, levels = combo_sectors),
      Subsector_lab = str_wrap(Subsector, 10)
    )

  ggplot(df, aes(rank, employ_stand)) +
    geom_rect(
      data = tibble(a = c(.6, Inf), b = c(-Inf, n + .5), c = -Inf, d = Inf),
      aes(xmin = a, xmax = b, ymin = c, ymax = d),
      stat = "unique", inherit.aes = FALSE, fill = "white", color = NA
    ) +
    ## bars total
    geom_col(width = .8, fill = "grey85") +
    ## colored waterfall bars
    geom_rect(
      aes(xmin = rank - .393, xmax = rank + .393, ymin = start, ymax = end,
          fill = Subsector, color = Subsector), size = .4
    ) +
    ## connections waterfall bars (none needed after the last bar)
    geom_linerange(
      data = df %>% filter(rank < n),
      aes(xmin = rank + .408, xmax = rank + .6, y = end),
      size = .4, color = "grey25", linetype = "22"
    ) +
    ## value label stays on the total (grey) bar, as in k1/k2
    geom_text(
      aes(y = employ_stand + sign(employ_stand) * .05, label = employ_lab),
      family = "Roboto Condensed", size = 8, hjust = .5, color = "grey25"
    ) +
    ## % label moves onto its own coloured (partial) segment instead -- bold,
    ## in that sector's own color, per your call
    geom_text(
      aes(y = end + sign(perc) * .035, label = pct_lab, color = Subsector),
      family = "Roboto Condensed", size = 9, fontface = "bold", hjust = .5,
      show.legend = FALSE
    ) +
    labs(title = title_text) +
    coord_cartesian(clip = "off") +
    scale_x_continuous(expand = c(0, 0), limits = c(.45, n + .55),
                        breaks = 1:n, labels = unique(df$Subsector_lab)) +
    scale_y_continuous(breaks = 0:5/5, limits = c(NA, 1.22)) +
    scale_fill_manual(values = combo_palette, name = "Sector") +
    scale_color_manual(values = combo_palette, name = "Sector") +
    theme_minimal() +
    theme(
      axis.title = element_blank(),
      axis.text.y = element_blank(),
      # Bigger type throughout, raised a second time (still not legible
      # enough on zoom per your last message) -- axis/legend text roughly
      # +6pt over the previous round now, and the legend keys get explicit
      # size/spacing below so the rows don't crowd together at this size.
      axis.text.x = element_text(size = 23),
      panel.grid = element_blank(),
      legend.text = element_text(size = 24, margin = margin(t = 4, b = 4)),
      legend.title = element_text(size = 26, face = "bold"),
      legend.key.size = unit(1.5, "cm"),
      legend.key.spacing.y = unit(0.12, "cm"),
      plot.title = ggtext::element_textbox_simple(
        family = "Roboto Black", face = "bold", size = 32, color = "grey25",
        box.color = "transparent", fill = "white",
        padding = margin(10, 10, 6, 10)
      )
    )
}

p1_combo <- k_plot_combo(GHG_World_sectors_SA_sub, GHG_World_sectors_SA_sub2,
                          "South America (2023)")
p2_combo <- k_plot_combo(GHG_World_sectors_PE_sub, GHG_World_sectors_PE_sub2,
                          "Top 5 global emitters (2023)")

# Stacked one over the other ("/"), single legend collected from both panels,
# legend back on the side now that there's only one to place.
combo <- (p1_combo / p2_combo) +
  plot_layout(guides = "collect") +
  plot_annotation(
    title = "Greenhouse gas emissions by sector",
    subtitle = "Values in MtCO₂e · 2023 only, not cumulative across years",
    caption = paste0(
      "South America: Argentina, Bolivia, Brazil, Chile, Colombia, Ecuador, Guyana, Paraguay, Peru, Suriname, Uruguay, Venezuela.\n",
      "Top 5 emitters: China, United States, India, European Union (27), Russia."
    ),
    theme = theme(
      plot.title = ggtext::element_textbox_simple(
        family = "Roboto Black", face = "bold", size = 34, color = "grey25"),
      plot.subtitle = element_text(size = 28, color = "grey35", margin = margin(t = 4, b = 6)),
      plot.caption = element_text(size = 20, color = "grey45", margin = margin(t = 12))
    )
  ) &
  theme(legend.position = "right")

if (interactive()) combo

# A PNG will always pixelate past its native resolution when zoomed enough
# -- that's true of any raster image, not something DPI alone fixes. DPI
# raised again (450 -> 600) and the canvas widened to give the now-larger
# type room, but for genuinely zoom-proof quality (in Word or anywhere else)
# use the PDF below instead: it's vector, so it stays crisp at any zoom.
ggsave("GHG_World_sectors_combined.png", combo, width = 25, height = 17, dpi = 600,
       bg = "transparent", path = "pypsa_sa/output/figures")
ggsave("GHG_World_sectors_combined.pdf", combo, width = 25, height = 17, bg = "transparent",
       device = cairo_pdf, path = "pypsa_sa/output/figures")
#-----------------------------------------------------------------------------------------------