;------------------------------------------------------------------
;external EXT_LIB "/wxtiles/whuang/gfs/gtg.so"
 external EXT_LIB "/wxtiles/whuang/plot_gfs2/gtg.so"
;------------------------------------------------------------------
;Load local functions
;TURB_HOME = "/wxtiles/whuang/plot_gfs2"

 load "$TURB_HOME/date_utils.ncl"
 load "$TURB_HOME/wxtiles_utils.ncl"
 load "$TURB_HOME/wxtiles_resource.ncl"
 load "$TURB_HOME/decode_pirep.ncl"
 load "$TURB_HOME/plot_pirep.ncl"
 load "$TURB_HOME/gen_turb_stats_file.ncl"
 load "$TURB_HOME/record_pirep_stats.ncl"
;------------------------------------------------------------------
 idxTime=0

 if(isdefined("gfsFilename")) then
    gfsFile = addfile(gfsFilename, "r")
 else
    print("Need to define gfsFile. Quit.")
    exit
 end if

 if(isdefined("pirepFilename")) then
    pirep_flnm = pirepFilename
 else
    pirep_flnm = "/wxtiles/whuang/gfs/data/pirep_1463788800.txt"
 end if

 if(.not. isdefined("debug")) then
    debug = False
 end if

 if(isdefined("pirepStatsFile")) then
    pirep_stats_flnm = pirepStatsFile
 else
    pirep_stats_flnm = "/wxtiles/whuang/gfs_data/pirep_stats.nc"
 end if

 if(.not. isdefined("datestr")) then
    datestr = get_time_str()
 end if

 datestamp = todouble(datestr)

 if(.not. fileexists(pirep_stats_flnm)) then
    gen_turb_stats_file(pirep_stats_flnm)
 end if

 print("")
 print("Verifying gfsFilename: " + gfsFilename + ", PIREP filename: " + pirep_flnm)

 record_pirep_stats(gfsFile, pirep_flnm, pirep_stats_flnm, datestamp)

