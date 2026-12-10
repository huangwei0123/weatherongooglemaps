#!/bin/bash

 set -x

 export TURB_HOME=/wxtiles/whuang/plot_gfs2

#debug=False
 debug=True
 data_dir=/wxtiles/whuang/gfs_data
 pirepStatsFile=${data_dir}/pirep_stats.nc

 time /opt/local/ncarg/bin/ncl -Q \
     "pirepStatsFile=\"$pirepStatsFile\"" \
     "debug=$debug" \
     /wxtiles/whuang/plot_gfs2/turb_scatter_plot.ncl

