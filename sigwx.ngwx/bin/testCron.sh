#!/bin/bash
source /opt/ngwx/bin/ngwxvars.sh

############
# This script runs as a cron job from /etc/cron.d/ngwxCron, once per minute.
# Touching this script file will cause it to launch the commands below
# at the next 1-minute cron interval.  Useful for easy testing of a cron-launched procedure.

recent_1m=`date --date "now -1 minutes" +%Y%m%d%H%M%S`
recent_5m=`date --date "now -5 minutes" +%Y%m%d%H%M%S`
tThisCron=`date  -r $0 +%Y%m%d%H%M%S`
if [ "$tThisCron" -ge "$recent_5m" ]; then
	echo "Main Cron-tester is too new; exiting ..."
	exit
fi

shopt -s nullglob
for tTestCron in $( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )/testCron-*.sh
do
	tThisCron=`date  -r $tTestCron +%Y%m%d%H%M%S`
	if [ "$tThisCron" -ge "$recent_1m" ]; then
		f=`basename $tTestCron`
		f=${f##*/}
		logFile=/var/log/ngwx/${f%.*}.log
		echo "executing $tTestCron with output to $logFile ..."
		eval ${tTestCron} >> $logFile 2>&1
	fi
done
exit
