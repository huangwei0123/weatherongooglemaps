;------------------------------------------------------------------
;external EXT_LIB "/wxtiles/whuang/gfs/gtg.so"
 external EXT_LIB "/wxtiles/whuang/plot_gfs2/gtg.so"
;------------------------------------------------------------------
;Load local functions
 script_dir = "/wxtiles/whuang/plot_gfs2/"

 load script_dir + "wxtiles_utils.ncl"
 load script_dir + "wxtiles_resource.ncl"
 load script_dir + "decode_pirep.ncl"
 load script_dir + "plot_pirep.ncl"
;------------------------------------------------------------------
 idxTime=0

 if(isdefined("gfsNCflnm")) then
    gfsFile = addfile(gfsNCflnm, "r")
 else
    print("Need to define gfsNCflnm. Quit.")
    exit
 end if

 if(isdefined("pirepFile")) then
    pirep_flnm = pirepFile
 else
    pirep_flnm = script_dir + "data/pirep_1463788800.txt"
 end if

 if(.not. isdefined("debug")) then 
    debug = False
 end if
 
 if(.not. isdefined("fcHour")) then
    fcHour = 06
 end if

 if(.not. isdefined("flPressure")) then
    flPressure  = "500"
 end if

 if(.not. isdefined("productName")) then
    productName = "GTG"
 end if

 idxTime=fcHour / 6

 opt             = True
 opt@debug       = debug
 opt@idxTime     = idxTime
 opt@productName = productName
 opt@flPressure  = flPressure
 opt@fcHour      = fcHour
 opt@pirep_flnm  = pirep_flnm

 plot_pirep(gfsFile, opt)

