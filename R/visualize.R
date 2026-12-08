# Charts for the tennis lesson analysis.
# Reads the SQLite database built by scripts/run_analysis.py, queries it with
# SQL from R (DBI + RSQLite), and saves charts to figures/.
#
# Run from the project root:  Rscript R/visualize.R

suppressPackageStartupMessages({
  library(DBI)
  library(RSQLite)
  library(dplyr)
  library(ggplot2)
})

dir.create("figures", showWarnings = FALSE)
con <- dbConnect(RSQLite::SQLite(), "data/club_lessons.db")

ink    <- "#1F2933"
muted  <- "#7B8794"
accent <- "#C8553D"   # clay-court orange
base   <- "#B8C4CE"

theme_club <- function() {
  theme_minimal(base_size = 12) +
    theme(
      plot.title       = element_text(face = "bold", color = ink, size = 14),
      plot.subtitle    = element_text(color = muted, margin = margin(b = 10)),
      plot.caption     = element_text(color = muted, size = 9, hjust = 0),
      axis.text        = element_text(color = ink),
      axis.title       = element_text(color = muted),
      panel.grid.minor = element_blank(),
      plot.title.position = "plot"
    )
}
caption_txt <- "Simulated data for one 12-week summer season. Analysis by Vence N'tcha."

# 1. Demand heatmap: weekday x start hour --------------------------------------
demand <- dbGetQuery(con, "
  SELECT CAST(strftime('%w', lesson_date) AS INTEGER) AS dow,
         CAST(substr(start_time, 1, 2) AS INTEGER)    AS hour,
         COUNT(*)                                      AS lessons
  FROM lessons
  GROUP BY dow, hour")

day_labels <- c("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat")
demand <- demand %>%
  mutate(day = factor(day_labels[dow + 1], levels = rev(c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"))),
         hour_lbl = factor(sprintf("%d %s", ifelse(hour > 12, hour - 12, hour), ifelse(hour >= 12, "pm", "am")),
                           levels = sprintf("%d %s", ifelse(7:19 > 12, 7:19 - 12, 7:19), ifelse(7:19 >= 12, "pm", "am"))))

p1 <- ggplot(demand, aes(hour_lbl, day, fill = lessons)) +
  geom_tile(color = "white", linewidth = 0.6) +
  scale_fill_gradient(low = "#F4F1EC", high = accent, name = "Lessons\nbooked") +
  labs(title = "Lesson demand drops sharply from noon to 3 pm",
       subtitle = "Lessons booked by weekday and start time. Weekend mornings and weekday late afternoons are the peaks.",
       x = NULL, y = NULL, caption = caption_txt) +
  theme_club() +
  theme(panel.grid = element_blank())
ggsave("figures/01_demand_heatmap.png", p1, width = 10, height = 4.6, dpi = 200, bg = "white")

# 2. Revenue per coaching hour by lesson type -----------------------------------
rev_hour <- dbGetQuery(con, "
  SELECT lesson_type,
         SUM(revenue) / (SUM(minutes) / 60.0) AS revenue_per_hour
  FROM lessons
  WHERE status = 'Completed'
  GROUP BY lesson_type") %>%
  mutate(is_clinic = lesson_type == "Junior Clinic",
         lesson_type = reorder(lesson_type, revenue_per_hour))

p2 <- ggplot(rev_hour, aes(revenue_per_hour, lesson_type, fill = is_clinic)) +
  geom_col(width = 0.65) +
  geom_text(aes(label = scales::dollar(round(revenue_per_hour))), hjust = -0.15, color = ink, size = 3.8) +
  scale_fill_manual(values = c(`TRUE` = accent, `FALSE` = base), guide = "none") +
  scale_x_continuous(labels = scales::dollar, expand = expansion(mult = c(0, 0.15))) +
  labs(title = "Junior clinics earn nearly twice as much per coaching hour as private lessons",
       subtitle = "Revenue per coach hour, completed lessons only",
       x = NULL, y = NULL, caption = caption_txt) +
  theme_club() +
  theme(panel.grid.major.y = element_blank())
ggsave("figures/02_revenue_per_coach_hour.png", p2, width = 9, height = 4.2, dpi = 200, bg = "white")

# 3. Cancellation rate by booking lead time ------------------------------------
cancel <- read.csv("output/07_cancellations_by_lead_time.csv") %>%
  mutate(booked_ahead = factor(booked_ahead, levels = booked_ahead),
         highlight = booked_ahead == "0-1 days")

p3 <- ggplot(cancel, aes(booked_ahead, cancel_rate_pct, fill = highlight)) +
  geom_col(width = 0.6) +
  geom_text(aes(label = paste0(cancel_rate_pct, "%")), vjust = -0.5, color = ink, size = 3.8) +
  scale_fill_manual(values = c(`TRUE` = accent, `FALSE` = base), guide = "none") +
  scale_y_continuous(labels = function(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.15))) +
  labs(title = "Same-day and next-day bookings cancel 2.5 times as often",
       subtitle = "Cancellation rate by how far ahead the lesson was booked (rain days excluded)",
       x = "Booked ahead", y = NULL, caption = caption_txt) +
  theme_club() +
  theme(panel.grid.major.x = element_blank())
ggsave("figures/03_cancellations_by_lead_time.png", p3, width = 8, height = 4.4, dpi = 200, bg = "white")

# 4. Weekly revenue across the season ------------------------------------------
weekly <- dbGetQuery(con, "
  SELECT date(lesson_date, '-6 days', 'weekday 1') AS week_start,
         SUM(CASE WHEN status = 'Completed' THEN revenue ELSE 0 END) AS earned,
         SUM(CASE WHEN status <> 'Completed' THEN revenue ELSE 0 END) AS lost
  FROM lessons
  GROUP BY week_start
  ORDER BY week_start") %>%
  mutate(week_start = as.Date(week_start))

p4 <- ggplot(weekly, aes(week_start)) +
  geom_line(aes(y = earned), color = ink, linewidth = 1) +
  geom_point(aes(y = earned), color = ink, size = 1.8) +
  geom_col(aes(y = lost), fill = accent, width = 4, alpha = 0.85) +
  annotate("text", x = weekly$week_start[8], y = max(weekly$lost) * 1.3, label = "Revenue lost to cancellations and no-shows",
           hjust = 0, color = accent, size = 3.4) +
  scale_y_continuous(labels = scales::dollar) +
  scale_x_date(date_labels = "%b %d", date_breaks = "2 weeks") +
  labs(title = "Revenue peaks from late June to mid-July, then tapers in August",
       subtitle = "Weekly revenue earned (line) and lost (bars)",
       x = NULL, y = NULL, caption = caption_txt) +
  theme_club()
ggsave("figures/04_weekly_revenue.png", p4, width = 9, height = 4.4, dpi = 200, bg = "white")

dbDisconnect(con)
cat("Saved 4 charts to figures/\n")
