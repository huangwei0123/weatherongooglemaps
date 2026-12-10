#!/bin/bash

 set -x

 web_dir=/opt/ngwx/published-tiles/fog_tile

 json_template=json_template

 echo "json_template" > json_template

 for f in eKeys-forecastHour.json  eKeys-issue_time.json  eKeys.json  eKeys-validtimes.json  eKeys-zoomLevel.json
 do
    echo "   #------------------------------------------------------------------" >> json_template
    echo "   #    Template of $f" >> json_template
    echo "   #------------------------------------------------------------------" >> json_template
    echo "   \"\"\"" >> json_template
    cat $web_dir/$f >> json_template
   #lines=`cat $web_dir/$f`
   #for line in $lines
   #do
   #    echo "\t\t${line}" >> json_template
   #done
    echo "   \"\"\"" >> json_template
 done

 exit 0

