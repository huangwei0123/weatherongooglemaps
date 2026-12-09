;------------------------------------------------------------------
;external EXT_LIB "/wxtiles/whuang/gfs/gtg.so"
 external EXT_LIB "/wxtiles/whuang/plot_gfs2/gtg.so"
;------------------------------------------------------------------
;Load local functions
 script_dir = "/wxtiles/whuang/plot_gfs2/"

 load script_dir + "date_utils.ncl"
 load script_dir + "wxtiles_utils.ncl"
 load script_dir + "wxtiles_resource.ncl"

 load script_dir + "decode_pirep.ncl"
 load script_dir + "plot_pirep.ncl"

 load script_dir + "gen_turb_stats_file.ncl"
 load script_dir + "record_pirep_stats.ncl"
;------------------------------------------------------------------

 if(.not. isdefined("debug")) then
    debug = False
 end if

 if(isdefined("pirepStatsFile")) then
    pirep_stats_flnm = pirepStatsFile
 else
    pirep_stats_flnm = "/wxtiles/whuang/gfs_data/pirep_stats.nc"
 end if

 if(.not. fileexists(pirep_stats_flnm)) then
    gen_turb_stats_file(pirep_stats_flnm)
 end if

 print("")
 print("Score for: " + pirep_stats_flnm)

 read_pirep_stats(pirep_stats_flnm)

