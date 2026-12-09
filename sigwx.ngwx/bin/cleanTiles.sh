#!/bin/bash 

cleanIt() {
	bp=$1
	se=$2
	shopt -s nullglob
	for ttf in $(find -L ${bp} -depth -maxdepth 3 -regextype posix-extended -regex "${bp}/[^/]*/z_[0-9]+/t_[0-9]+" -type d)
	do
	#	echo "ttf = ${ttf}"
		ttg=`echo "$ttf" | egrep -o "/t_[0-9]+" | egrep -o "[0-9]+"`
	#	echo "ttg = ${ttg}" 
		if [ "$se" -ge "$ttg" ]; then
	#		echo "rm -fr ${ttf}"
			rm -fr ${ttf}
		fi
	done
}

cleanGFS() {
	bp=$1
	se=$2
	for ttf in $(find ${bp} -depth -maxdepth 3 -regextype posix-extended -regex "${bp}/gfs[^/]*\.r[0-9]+\.[^/]*" -type l)
	do
#		echo "ttf = ${ttf}"
		ttg=`echo "$ttf" | egrep -o "\.r[0-9]+\." | egrep -o "[0-9]+"`
#		echo "ttg = ${ttg}" 
		if [ "$se" -ge "$ttg" ]; then
#			echo "rm -fr ${ttf}"
			rm -fr ${ttf}
		fi
	done
}

cleanCDF() {
	bp=$1
	se=$2
	shopt -s nullglob
	for ttf in $(find ${bp} -depth -maxdepth 3 -regextype posix-extended -regex "${bp}/gfs[^/]*\.r[0-9]+\.[^/]*" -type f)
	do
#		echo "ttf = ${ttf}"
		ttg=`echo "$ttf" | egrep -o "\.r[0-9]+\." | egrep -o "[0-9]+"`
#		echo "ttg = ${ttg}" 
		if [ "$se" -ge "$ttg" ]; then
#			echo "rm -fr ${ttf}"
			rm -fr ${ttf}
		fi
	done
}

cleanWxDraw() {
	bp=$1
	se=$2
	shopt -s nullglob
	for ttf in $(find -H ${bp} -depth -maxdepth 1 -regextype posix-extended -regex "${bp}/[0-9]+\.(high|low|pw|sf)" -type f)
	do
#		echo "ttf = ${ttf}"
		ttg=`echo "$ttf" | egrep -o "[0-9]+"`
#		echo "ttg = ${ttg}" 
		if [ "$se" -ge "$ttg" ]; then
#			echo "rm -fr ${ttf}"
			rm -fr ${ttf}
		fi
	done
}
#########################################################
echo "`date +'%Y%m%d %H:%M:%S'`:  Removing broken symlinks (e.g., stale validTime_nnnnnnnn links) ..." >> /var/log/ngwx/cleanTiles.log
find -L /opt/ngwx/published-tiles -type l -delete
find -L /var/cache/ngwx/map-images -type l -delete

echo "`date +'%Y%m%d %H:%M:%S'`:  Cleaning old tiles ..." >> /var/log/ngwx/cleanTiles.log

#####
# Something like this run once per day -ish, should do the trick ...
epochLifetime=1800 # 1800 minutes = 30 hours
staleDate=`date --date "now -$epochLifetime minutes" +'%Y%m%d %H:00:00'`
staleEpoch=`date --date "${staleDate}"  +%s`

cleanIt /opt/ngwx/published-tiles $staleEpoch
cleanIt /var/cache/ngwx/sliced-images $staleEpoch
cleanIt /var/cache/ngwx/map-images $staleEpoch
cleanGFS /var/cache/ngwx/gfs_data $staleEpoch
cleanCDF /var/cache/ngwx/gfs_nc_data $staleEpoch
cleanWxDraw /var/cache/ngwx/wxdraw_data $staleEpoch

#####
# Tiles are CLEANed; now make them SHINE ...
/opt/ngwx/bin/updateKeys.sh

echo "`date +'%Y%m%d %H:%M:%S'`:  ... tiles are clean and shiny." >> /var/log/ngwx/cleanTiles.log

exit
