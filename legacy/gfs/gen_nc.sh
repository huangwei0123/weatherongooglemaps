#!/bin/bash

 set -x

#. /home/www-data/.bashrc
#. ~/.bashrc

 export TURB_HOME=/Users/weihuang/gm/gfs

 data_dir=/Users/weihuang/scratch/data
 debug=False
#debug=True

 if (( $# == 2 ))
 then
    anHour=$1
    fcHour=$2
   #echo "anHour=$anHour"
   #echo "fcHour=$fcHour"
 else
    anHour=0
    fcHour=0
 fi

 time ncl \
	"data_dir=\"$data_dir\"" \
	"debug=$debug" \
	"fcHour=$fcHour" \
	"anHour=$anHour" \
	${TURB_HOME}/convert2netcdf.ncl

 exit 0

