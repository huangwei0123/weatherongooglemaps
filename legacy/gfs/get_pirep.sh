#!/bin/bash

 set -x

 . ~/.bashrc

 work_dir=/wxtiles/whuang/gfs/data
 remote_flnm='https://www.aviationweather.gov/adds/dataserver_current/httpparam?dataSource=pireps&requestType=retrieve&format=csv&hoursBeforeNow=1'

 cd $work_dir

 datestr=`python date.py`
 wget ${remote_flnm}
 mv httppa* pirep_${datestr}.txt

 days_to_keep_data=5
 seconds2keep=$[$days_to_keep_data*86400]
 old_datestr=$[$datestr-$seconds2keep]
 rm -f pirep_${old_datestr}.txt

