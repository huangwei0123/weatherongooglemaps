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
	tilePath=./ir_sat_tile/z_${zoomLevel}/t_${gmtimestamp}
	mkdir -p ${tilePath}
# http://universalwx.wdtinc.com/swarmweb/tile/globalirgrid/2015-04-09T17:30:00Z/1/0/1.png
	echo "Scraping images for timestamp = ${ts} at zoom-level ${zoomLevel} ..."
	for (( x=0; x<${xyMax}; x++ )) ; do
		for (( y=0; y<${xyMax}; y++ )) ; do
			nVal=$(( ( y * ${xyMax} ) + x ))
			# Choose xyz or N filename formatting.  N-format required for stitching into map (montage)
#			fName=ir_sat_tile_x_${x}_y_${y}_z_${zoomLevel}.png.${nVal}
			fName=ir_sat_tile_z_${zoomLevel}_N${nVal}.png
			curl --silent --retry 3 --retry-delay 6 --max-time 12 http://universalwx.wdtinc.com/swarmweb/tile/globalirgrid/${ts}/${zoomLevel}/${x}/${y}.png -o "${tilePath}/${fName}"
		done
	done
done
IFS=${oldIFS}

############
# gm the map as follows:
# 	* Color map reduction to 4-gray-scale for Honeywell EPIC
#	* Resolution reduction as appropriate for Honeywell EPIC's single zoom level
#	* Slice the map into tiles per Honeywell EPIC specs
#	* Convert the tiles into raw images for subsequent encoding to EPIC rle, zlib, etc. specs.

############
# Compose the tiles into a map (for subsequent gm processing) ...
echo "Montaging ..."
fScene=ir_sat_tile_z_${zoomLevel}_N%d.png
gm montage -mode concatenate -geometry 256x256 -tile ${xyMax}x${xyMax} -scenes 0-${nMax} ${tilePath}/${fScene} ./map_z_${zoomLevel}.png

############
echo "Reducing bit-depth to 4-color grayscale (2-bit) ..."
gm convert -verbose -colors 4 -colorspace GRAY ./map_z_${zoomLevel}.png ./map_z_${zoomLevel}-c4g.png

echo "Done!"
exit
