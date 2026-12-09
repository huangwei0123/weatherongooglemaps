#!/bin/bash

 set -x

 data_dir=/wxtiles/whuang/gfs_data

#debug=False
 debug=True

 pirepStatsFile=${data_dir}/pirep_stats.nc

 time /opt/local/ncarg/bin/ncl -Q \
     "debug=$debug" \
     "pirepStatsFile=\"$pirepStatsFile\"" \
     /wxtiles/whuang/plot_gfs2/turb_score.ncl

