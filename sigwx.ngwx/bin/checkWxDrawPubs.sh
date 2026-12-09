#!/bin/bash
#########################################################################################################################
# This script runs as a Cron job to periodically check for publications of SigWx data from WxDraw.
# If new data is found, pre-rendering of the data into image tiles is performed.
#########################################################################################################################
dataPath=/var/cache/ngwx/wxdraw_data
tileBasePath=/opt/ngwx/published-tiles
newPubs=false

cd /opt/ngwx/bin

#echo "`date +'%Y%m%d %H:%M:%S'`:  Checking for new WxDraw pubs ..." >> /var/log/ngwx/checkWxDrawPubs.log

checkWxDraw() {
    prodName=$1
    fileSuffix=$2
    tilePath=${tileBasePath}/${prodName}_tile/z_2
    shopt -s nullglob

    # Check the validTime for all WxDraw pubs in the dataPath ...
    for wdFile in $(find -H ${dataPath} -depth -maxdepth 1 -regextype posix-extended -regex "${dataPath}/[0-9]+\.${fileSuffix}" -type f)
    do
        #echo "wdFile = ${wdFile}"
        wdPubTime=`echo "$wdFile" | egrep -o "[0-9]+"`
        tileFile=${tilePath}/t_${wdPubTime}/${prodName}_tile_x_1_y_1_z_2.png
        # Look for pre-rendered SigWx tiles (zoomLevel=2) for the given WxDraw pub ...
        if [ -f ${tileFile} ]; then
            #echo "tileFile (${tileFile}) exists."
            continue;
        fi
        # Pre-render the SigWx tile images as needed ...
        echo "`date +'%Y%m%d %H:%M:%S'`:  pre-rendering SigWx for ${wdFile} ..." >> /var/log/ngwx/checkWxDrawPubs.log
#        echo "./multiTiler -P ${prodName} -z 0 1 2 3 4 5 6 -j 4 -k -m ${wdFile} >> /var/log/ngwx/checkWxDrawPubs.log 2>&1 &"
        ./multiTiler -P ${prodName} -z 0 1 2 3 4 5 6 -j 4 -k -m ${wdFile} >> /var/log/ngwx/checkWxDrawPubs.log 2>&1 &
#        ./multiTiler -P ${prodName} -z 0 1 2 3 -j 2 -k -m ${wdFile} >> /var/log/ngwx/checkWxDrawPubs.log 2>&1 &
        newPubs=true
    done
}

checkWxDraw highlevel_symbols high
checkWxDraw lowlevel_symbols low
checkWxDraw surface_symbols sf
checkWxDraw preliminary_symbols pw

if [ "$newPubs" = true ]; then
    ./updateKeys.sh
fi

exit
