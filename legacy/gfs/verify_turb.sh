#!/bin/bash

 set -x

 . ~/.bashrc

 export TURB_HOME=/wxtiles/whuang/plot_gfs2

 gfs_data_dir=/wxtiles/whuang/gfs_data
 pirep_data_dir=/wxtiles/whuang/gfs/data

 cd $gfs_data_dir

 datestr=`python ${TURB_HOME}/date.py`
 pirepFilename=${pirep_data_dir}/pirep_${datestr}.txt
 pirep_stats_flnm=${gfs_data_dir}/pirep_stats.nc
 gfsFilename=${gfs_data_dir}/gfs.${datestr}.nc

#debug=False
 debug=True

 if [ -f $pirepFilename ]
 then
     /opt/local/ncarg/bin/ncl -Q \
     "debug=$debug" \
     "gfsFilename=\"$gfsFilename\"" \
     "pirepFilename=\"$pirepFilename\"" \
     "pirep_stats_flnm=\"$pirep_stats_flnm\"" \
     "datestr=\"$datestr\"" \
     /wxtiles/whuang/plot_gfs2/turb_verification.ncl
 fi

