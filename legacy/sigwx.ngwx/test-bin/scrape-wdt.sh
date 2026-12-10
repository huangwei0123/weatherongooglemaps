#!/bin/bash
############
# zoomLevel can be 1..19
zoomLevel=${1-"5"}

xyMax=$(( 2 ** ${zoomLevel} ))
nMax=$(( ( ${xyMax} * ${xyMax} ) -1 ))

############
# Get the valid timestamps ...
#timeStamp=`curl --silent --retry 10 --retry-delay 90 --max-time 15 http://universalwx.wdtinc.com/swarmweb/valid_frames?product=globalirgrid`
timeStamp=`curl --silent --retry 10 --retry-delay 90 --max-time 15 http://universalwx.wdtinc.com/swarmweb/valid_frames?product=globalirgrid | egrep -o "[^,]+$"`

############
# Get the tiles ...
oldIFS=${IFS}
IFS=","
for ts in ${timeStamp} ; do
	echo $ts
	gmtimestamp=`date --date "${ts}" +%s`
	tilePath=/opt/ngwx/published-tiles/ir_sat_tile/z_${zoomLevel}/t_${gmtimestamp}
	mkdir -p ${tilePath}
	# http://universalwx.wdtinc.com/swarmweb/tile/globalirgrid/2015-04-09T17:30:00Z/1/0/1.png
	echo "Scraping images for timestamp = ${ts} at zoom-level ${zoomLevel} ..."
	for (( x=0; x<${xyMax}; x++ )) ; do
		for (( y=0; y<${xyMax}; y++ )) ; do
			nVal=$(( ( y * ${xyMax} ) + x ))
	#		echo "curl --silent --retry 3 --retry-delay 6 --max-time 12 http://universalwx.wdtinc.com/swarmweb/tile/globalirgrid/${timeStamp}/${zoomLevel}/${x}/${y}.png -o \"girg_z_${zoomLevel}_x_${x}_y_${y}.png\" "
	#		curl --silent --retry 3 --retry-delay 6 --max-time 12 http://universalwx.wdtinc.com/swarmweb/tile/globalirgrid/${timeStamp}/${zoomLevel}/${x}/${y}.png -o "girg_z_${zoomLevel}_x_${x}_y_${y}.png"
	#		echo "curl --silent --retry 3 --retry-delay 6 --max-time 12 http://universalwx.wdtinc.com/swarmweb/tile/globalirgrid/${timeStamp}/${zoomLevel}/${x}/${y}.png -o \"${tilePath}/ir_sat_tile_t_${gmtimestamp}_x_${x}_y_${y}_z_${zoomLevel}.png\""
			curl --silent --retry 3 --retry-delay 6 --max-time 12 http://universalwx.wdtinc.com/swarmweb/tile/globalirgrid/${ts}/${zoomLevel}/${x}/${y}.png -o "${tilePath}/ir_sat_tile_x_${x}_y_${y}_z_${zoomLevel}.png"
	#		curl --retry 3 --retry-delay 6 --max-time 12 http://universalwx.wdtinc.com/swarmweb/tile/globalirgrid/$timeStamp/$zoomLevel/$x/$y.png -o "girg_z_$zoomLevel_x_$x_y_$y.png"
		done
	done
done
IFS=${oldIFS}

/opt/ngwx/bin/updateKeys.sh

echo "Done!"
exit
