#!/bin/bash

 set -x

 . ~/.bashrc

 export TURB_HOME=/wxtiles/whuang/plot_gfs2

 gfs_data_dir=/wxtiles/whuang/gfs_data
 pirep_data_dir=/wxtiles/whuang/gfs/data

 cd $gfs_data_dir

#datestr=`python ${TURB_HOME}/date.py`
 datestr=1467849600
 datestr=$[$datestr-21600]
 pirepFilename=${pirep_data_dir}/pirep_${datestr}.txt
 pirep_stats_flnm=${gfs_data_dir}/pirep_stats.nc

 gfsdatestr=$[$datestr-21600]
 gfsFilename=${gfs_data_dir}/gfs.${gfsdatestr}.nc

#debug=False
 debug=True

  /opt/local/ncarg/bin/ncl -Q \
     "debug=$debug" \
     "gfsFilename=\"$gfsFilename\"" \
     "pirepFilename=\"$pirepFilename\"" \
     "pirep_stats_flnm=\"$pirep_stats_flnm\"" \
     "datestr=\"$datestr\"" \
     /wxtiles/whuang/plot_gfs2/pirep_scale.ncl

