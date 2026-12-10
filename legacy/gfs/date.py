from datetime import datetime
import calendar
import os

dtn = datetime.now()

time_interval = 6

start_year  = dtn.year
start_month = dtn.month
start_day   = dtn.day
start_hour  = time_interval * (dtn.hour / time_interval)

start_time = datetime(start_year, start_month, start_day, start_hour, 0, 0)
#print "start_time = ", start_time
start_timestamp = calendar.timegm(start_time.timetuple())
#print "start_timestamp = ", start_timestamp
print start_timestamp

