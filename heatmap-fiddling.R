rm(list=ls())
library(data.table)
library(readr)
library(lubridate)

transactions <- fread("/home/joel/data/CDNOW_master.txt", 
                      header = FALSE,   colClasses = c("integer", "integer", "integer", "numeric"), 
                      select = c(1,2))

colnames(transactions) <- c("CustomerID", "TransactionDate")

# Step 2: Calculate Day1 for Each Customer
day1 <- transactions[, .(Day1 = min(TransactionDate)), by = .(CustomerID)]

# Calculate Day of Week for Initial Transaction for Each Customer

day1[, T1DayOfWeek := wday(ymd(Day1), week_start = 1)]

# aggregate transactions by customer_id and date, with
# number of records as count
transactions <- transactions[, .(count = .N), by = .(CustomerID, TransactionDate)]

# merge transactions with day1
transactions <- merge(transactions, day1, by = "CustomerID", all.x = TRUE)
# days between transaction and first customer transaction
transactions[, days_sfp := as.integer(difftime(ymd(TransactionDate), ymd(Day1), units = "days"))]

transactions[, weeks_sfp := round(days_sfp / 7)]

# year year and week for each 'Day1' value
transactions[, Day1Year := year(ymd(Day1))]
transactions[, Day1WeekOfYear := isoweek(ymd(Day1))]
transactions[, Day1YearMonth := as.integer(paste0(Day1Year, sprintf("%02d", Day1WeekOfYear)))]

# define segment: weekend or weekday acquisition
transactions[, segment_code := ifelse(T1DayOfWeek %in% c(6, 7), "weekend", "weekday")]

transactions[, .N, by = .(segment_code)]

## COHORT COUNT : WE NEED THE NUMBER OF CUSTOMERS IN EACH COHORT  
## AS OF THE FIRST WEEK; NOTE THIS IS NOT THE SAME AS THE NUMBER OF CUSTOMERS
## WHO MADE A PURCHASE IN A GIVEN WEEK

## THIS WILL BE THE COUNT OF CUSTOMERS FOR WEEKS_SFP == 0
cohort_sizes <- transactions[
  weeks_sfp == 0,
  .(cohort_size = uniqueN(CustomerID)),
  by = .(Day1YearMonth, segment_code)]  


# keep only records 2...N within each customer_id group
#repeat_transactions <- transactions[, if (.N > 1) .SD[2:.N], by = CustomerID]

# aggregate repeat_transactions by Day1YearMonth, elapsed_week, segment_code
# compute sum of count and number of unique customers
transactions_summary <- transactions[, .(
  total_count = sum(count),
  unique_customers = uniqueN(CustomerID)
), by = .(Day1YearMonth, weeks_sfp, segment_code)]

## merge cohort_sizes into transactions_summary
transactions_summary <- merge(transactions_summary, cohort_sizes, by = c("Day1YearMonth", "segment_code"), all.x = TRUE)  

library(ggplot2)
library(plotly)


p   <- ggplot(
  transactions_summary, aes(x = factor(segment_code), y = total_count)) +
  geom_boxplot() +
  xlab("Segment Code") +
  ylab("Total Count") +
  ggtitle("Distribution of Total Count by Segment Code")

ggplotly(p)


## GGJPLOT VERSION

library(ggplot2)
library(RColorBrewer)

## we need a cumulative total_count for the heatmap
## calculated by adding a new column that is the sum of total_count for each Day1YearMonth up to the current elapsed_week
## for each unique combination of segment_code + Day1YearMonth
transactions_summary <- transactions_summary[order(segment_code, Day1YearMonth, weeks_sfp)]
transactions_summary[, cumulative_count := cumsum(total_count), by = .(segment_code, Day1YearMonth)]



## NOW THE MONEY MEASURE: CUMULATIVE COUNT PER COHORT MEMBER, THROUGH TIME

transactions_summary[, cohort_performance := cumulative_count / cohort_size]


# use ggplot to create a heatmap; x is elapsed week, y is Day1YearMonth, fill is *CUMULATIVE* total_count
# only show elapsed_week > 0
heatmap <- ggplot(transactions_summary[weeks_sfp >= 0], aes(x = weeks_sfp, y = factor(Day1YearMonth), fill = cohort_performance))
heatmap <- heatmap + geom_tile(color = "white") +
  scale_fill_gradientn(colors = brewer.pal(9, "YlGnBu"), na.value = "grey90") +
  labs(title = "Cumulative Total Count Heatmap",
       x = "Elapsed Weeks Since First Purchase",
       y = "Customer Acquisition Week (YearWeek)",
       fill = "Cumulative Total Count") +
  theme_minimal() +
  facet_wrap(~ segment_code, ncol = 1) +
  theme(legend.position = "top",
        legend.direction = "horizontal")

  # Display the heatmap
print(heatmap)

ggplotly(heatmap)


## NO SEGMENT VERSION

cohort_sizes_noseg <- transactions[
  weeks_sfp == 0,
  .(cohort_size = uniqueN(CustomerID)),
  by = .(Day1YearMonth)]  

transactions_summary_noseg <- transactions[, .(
  total_count = sum(count),
  unique_customers = uniqueN(CustomerID)
), by = .(Day1YearMonth, weeks_sfp)]

## for each unique combination of segment_code + Day1YearMonth
transactions_summary_noseg <- transactions_summary_noseg[order(Day1YearMonth, weeks_sfp)]
transactions_summary_noseg[, cumulative_count := cumsum(total_count), by = .(Day1YearMonth)]

transactions_summary_noseg[, cohort_performance := cumulative_count / cohort_size]

heatmap_combined <- ggplot(transactions_summary_noseg[weeks_sfp >= 0], aes(x = weeks_sfp, y = factor(Day1YearMonth), fill = cohort_performance)) +
  geom_tile(color = "white") +
  scale_fill_gradientn(colors = brewer.pal(9, "Reds"), na.value = "grey90") +
  labs(title = "Cumulative Total Count Heatmap",
       x = "Elapsed Weeks Since First Purchase",
       y = "Customer Acquisition Week (YearWeek)",
       fill = "Cumulative Total Count") +
  theme_minimal() +
  theme(legend.position = "top",
        legend.direction = "horizontal")
 
ggplotly(heatmap_combined)

print(heatmap_combined)

 legend : {
                        orientation: 'h',
                        y:-0.15
                    },