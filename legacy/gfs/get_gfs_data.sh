#!/bin/sh

 set -x

 python /wxtiles/whuang/plot_gfs2/get_gfs_data.py > /wxtiles/whuang/gfs_data/log.out 2>&1

#Get GFS data, and convert GTG index into NetCDF4 file.
 /wxtiles/whuang/gfs_data/get_gfs_data.sh >> /wxtiles/whuang/gfs_data/log.out 2>&1

#Verify PIREP against 0.2 GFS data.
 /wxtiles/whuang/plot_gfs2/verify_turb.sh >> /wxtiles/whuang/gfs/data/log.out 2>&1

