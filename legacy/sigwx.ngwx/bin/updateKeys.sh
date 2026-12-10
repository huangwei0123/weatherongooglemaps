
#!/bin/bash 
echo "`date +'%Y%m%d %H:%M:%S'`:  Updating keys ..." >> /var/log/ngwx/dngwx_updater.log

keyIt() {
    prodName=$1
    ### Capture the time-key (e.g., issue_time) values ...
    tkl=$(find /opt/ngwx/published-tiles/${prodName}/z_1 -regextype posix-extended -regex "/opt/ngwx/published-tiles/${prodName}/z_1/t_[0-9]+" -type d | egrep -o "/t_[0-9]+" | egrep -o "[0-9]+" \
        | sort -nu \
        | sed -e 's/^\(.*\)$/"\1"/g' \
        | sed -e :a -e 'N;$!ba;s/\n/, /g' \
        ); printf "{\n\t\"product\": \"${prodName}\",\n\t\"keyName\": \"issue_time\",\n\t\"key_values\": [\n\t\t%s\n\t]\n}\n" "$tkl" \
        > /opt/ngwx/published-tiles/${prodName}/eKeys-issue_time.json

    ### Capture the forecastHour values (NOTE:  These are fairly static, which is why we're "capturing" them from a pre-existing .json file!)
    fhKey="{ " ; fhKey+=$( grep -Pzo '(?s)"keyName.*key_values.*\[.*\]' /opt/ngwx/published-tiles/${prodName}/eKeys-forecastHour.json | sed -e :a -e 'N;$!ba;s/\n//g;s/\t\+/ /g') ; fhKey+=" }" #; printf ",\n%s" "$fhKey"
    fhKeyVals=$(echo ${fhKey} | egrep -o ' [", 0-9]{12,}')

    ### COMPUTE the validTime values ...
    epochLifetime=180 # 180 minutes = 3 hours
    staleDate=`date --date "now -$epochLifetime minutes" +'%Y%m%d %H:00:00'`
    staleEpoch=`date --date "${staleDate}"  +%s`

    vtkl=$( echo $( set -- $(printf '"%s"\n' $(old_IFS=${IFS} ; IFS=' ' ; for fh_n in $(echo ${fhKeyVals} | sed -e 's/"//g; s/,//g') ; do for tk_n in $(echo ${tkl} | sed -e 's/"//g; s/,//g') ; do vt_n=$(( ${tk_n} + ( $fh_n * 3600 ) )); if [ "$vt_n" -le "$staleEpoch" ]; then continue; fi; echo $vt_n ; done ; done; IFS=${old_IFS} ) \
        | sort -u ); IFS=,; echo "$*" ) \
        ); printf "{\n\t\"key_values\": [\n\t\t%s\n\t]\n}\n" "$vtkl" \
        > /opt/ngwx/published-tiles/${prodName}/eKeys-validtimes.json
 
    ### Capture the flightLevel values (NOTE:  These are fairly static, which is why we're "capturing" them from a pre-existing .json file!)
    if [ -f "/opt/ngwx/published-tiles/${prodName}/eKeys-flightLevel.json" ]; then
        flKey="{ " ; flKey+=$( grep -Pzo '(?s)"keyName.*key_values.*\[.*\]' /opt/ngwx/published-tiles/${prodName}/eKeys-flightLevel.json | sed -e :a -e 'N;$!ba;s/\n//g;s/\t\+/ /g') ; flKey+=" }" #; printf ",\n%s" "$flKey"
    else
        flKey="{ \"keyName\": \"nullKey\", \"key_values\": [] }"
    fi

    ### Capture the zoomLevel values (NOTE:  These are fairly static, which is why we're "capturing" them from a pre-existing .json file!)
    zKey="{ " ; zKey+=$( grep -Pzo '(?s)"keyName.*key_values.*\[.*\]' /opt/ngwx/published-tiles/${prodName}/eKeys-zoomLevel.json | sed -e :a -e 'N;$!ba;s/\n//g;s/\t\+/ /g') ; zKey+=" }" #; printf ",\n%s" "$zKey"

    ### Store the combined keys for this product ...
    printf "{\n\t\"product\": \"${prodName}\",\n\t\"keys\": [\n\t\t{ \"keyName\": \"%s\", \"key_values\": [ %s ] },\n\t\t{ \"keyName\": \"%s\", \"key_values\": [ %s ] },\n\t\t%s,\n\t\t%s,\n\t\t%s\n\t]\n}\n" "issue_time" "$tkl" "validTime" "$vtkl" "$fhKey" "$flKey" "$zKey" > /opt/ngwx/published-tiles/${prodName}/eKeys.json

}

keySigWx() {
    prodName=$1
    shortName=$2
    ### Capture the time-key (e.g., issue_time) values ...
    tkl=$(find /var/cache/ngwx/wxdraw_data/ -regextype posix-extended -regex "/var/cache/ngwx/wxdraw_data/[0-9]+\.${shortName}" -type f | egrep -o "/[0-9]+" | egrep -o "[0-9]+" \
        | sort -nu \
        | sed -e 's/^\(.*\)$/"\1"/g' \
        | sed -e :a -e 'N;$!ba;s/\n/, /g' \
        ); printf "{\n\t\"product\": \"${prodName}\",\n\t\"keyName\": \"for_time\",\n\t\"key_values\": [\n\t\t%s\n\t]\n}\n" "$tkl" \
        > /opt/ngwx/published-tiles/${prodName}/eKeys-for_time.json

    ### COMPUTE the validTime values ...
    epochLifetime=0
    staleDate=`date --date "now -$epochLifetime minutes" +'%Y%m%d %H:00:00'`
    staleEpoch=`date --date "${staleDate}"  +%s`

    vtkl=$( echo $( set -- $(printf '"%s"\n' $(old_IFS=${IFS} ; IFS=' ' ; \
        for tk_n in $(echo ${tkl} | sed -e 's/"//g; s/,//g') ; do \
            if [ "$tk_n" -le "$staleEpoch" ]; then \
                continue; \
            fi; echo $tk_n ; done; IFS=${old_IFS} ) \
        | sort -u ); IFS=,; echo "$*" ) \
        ); printf "{\n\t\"key_values\": [\n\t\t%s\n\t]\n}\n" "$vtkl" \
        > /opt/ngwx/published-tiles/${prodName}/eKeys-validtimes.json
 
    ### Capture the zoomLevel values (NOTE:  These are fairly static, which is why we're "capturing" them from a pre-existing .json file!)
    zKey="{ " ; zKey+=$( grep -Pzo '(?s)"keyName.*key_values.*\[.*\]' /opt/ngwx/published-tiles/${prodName}/eKeys-zoomLevel.json | sed -e :a -e 'N;$!ba;s/\n//g;s/\t\+/ /g') ; zKey+=" }" #; printf ",\n%s" "$zKey"

    ### Store the combined keys for this product ...
    printf "{\n\t\"product\": \"${prodName}\",\n\t\"keys\": [\n\t\t{ \"keyName\": \"%s\", \"key_values\": [ %s ] },\n\t\t{ \"keyName\": \"%s\", \"key_values\": [ %s ] },\n\t\t%s\n\t]\n}\n" "for_time" "$tkl" "validTime" "$vtkl" "$zKey" > /opt/ngwx/published-tiles/${prodName}/eKeys.json

}
#####
# Consider moving the following and making it product-agnostic.  Also consider better ways (more timely?) for creating the key values returned by enumerate keys API ....

keyIt precip_tile
keyIt convec_precip_tile
keyIt wind_tile
keyIt icing_tile
keyIt turbulence_tile
keyIt fog_tile
keyIt surface_contours_tile
keyIt echo_top_tile

keySigWx highlevel_symbols_tile high
keySigWx lowlevel_symbols_tile low
keySigWx surface_symbols_tile sf
keySigWx preliminary_symbols_tile pw

####################################################
# Product: ir_sat_tile ...

### Capture the time-key (e.g., timestamp) values ...
tkl=$(find /opt/ngwx/published-tiles/ir_sat_tile -regextype posix-extended -regex "/opt/ngwx/published-tiles/ir_sat_tile/z_[0-9]+/t_[0-9]+" -type d | egrep -o "/t_[0-9]+" | egrep -o "[0-9]+" | sort -nu | sed -e 's/^\(.*\)$/"\1"/g' | sed -e :a -e 'N;$!ba;s/\n/, /g'); printf "{\n\t\"product\": \"ir_sat_tile\",\n\t\"keyName\": \"timestamp\",\n\t\"key_values\": [\n\t\t%s\n\t]\n}\n" "$tkl" > /opt/ngwx/published-tiles/ir_sat_tile/eKeys-timestamp.json

### Capture the zoomLevel values (NOTE:  These are fairly static, which is why we're "capturing" them from a pre-existing .json file!)
zKey="{ " ; zKey+=$( grep -Pzo '(?s)"keyName.*key_values.*\[.*\]' /opt/ngwx/published-tiles/ir_sat_tile/eKeys-zoomLevel.json | sed -e :a -e 'N;$!ba;s/\n//g;s/\t\+/ /g') ; zKey+=" }" #; printf ",\n%s" "$zKey"

### Store the combined keys for this product ...
printf "{\n\t\"product\": \"ir_sat_tile\",\n\t\"keys\": [\n\t\t{ \"keyName\": \"%s\", \"key_values\": [ %s ] },\n\t\t%s\n\t]\n}\n" "timestamp" "$tkl" "$zKey" > /opt/ngwx/published-tiles/ir_sat_tile/eKeys.json

echo "`date +'%Y%m%d %H:%M:%S'`:  ... keys updated." >> /var/log/ngwx/dngwx_updater.log

exit
