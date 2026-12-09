;--------------------------------------------------------------------------------------------
 external EXT_LIB "/Users/weihuang/gm/gfs/gtg.so"
;------------------------------------------------------------------
 load "/Users/weihuang/gm/gfs/date_utils.ncl"
 load "/Users/weihuang/gm/gfs/gtg_utils.ncl"
 load "/Users/weihuang/gm/gfs/gtg_scale_utils.ncl"
 load "/Users/weihuang/gm/gfs/convert_variable.ncl"
 load "/Users/weihuang/gm/gfs/gen_netcdf_file.ncl"
;------------------------------------------------------------------
 time_str = get_time_str()

 if(.not. isdefined("debug")) then 
    debug = False
 end if
 
 if(.not. isdefined("fcHour")) then
    fcHour = 0
 end if
 
 if(.not. isdefined("fcst_length")) then
    fcst_length = 72
 end if
 
 if(.not. isdefined("data_dir")) then
    data_dir = "/Users/weihuang/scratch/data"
 end if
 
 if(.not. isdefined("anHour")) then
    anHour = 18
   ;date_array = get_date_array(time_str)
   ;anHour = 6 * (date_array(3) / 6)
 end if
 
 if(.not. isdefined("resolution")) then
    resolution = "0p25"
 end if

 if(.not. isdefined("outFile")) then
   ;date_str = get_date_str(time_str)
    date_str = "2016072512"
    outFile = data_dir + "/gfs." + date_str + ".nc"
 end if

;--------------------------------------------------------------------------
;Remove files which are hours_fcst2hold hours old.
 hours_fcst2hold = 48
 old_time_str = tostring(toint64(time_str) - hours_fcst2hold * 3600)
;old_date_str = get_date_str_of_hours_before(time_str, hours_fcst2hold)
 old_date_str = get_date_str(old_time_str)

 dFile = "gfs." + old_date_str + ".nc"
 sFile = "gfs." + old_time_str + ".nc"

 system("cd " + data_dir + "; rm -f " + dFile + " " + sFile)

;--------------------------------------------------------------------------
 prev_flnm = data_dir + "/gfs.t" + sprinti("%2.2d", anHour) + "z.pgrb2." \
           + resolution + ".f" + sprinti("%3.3d", fcHour-6) + ".grb2"
 curr_flnm = data_dir + "/gfs.t" + sprinti("%2.2d", anHour) + "z.pgrb2." \
           + resolution + ".f" + sprinti("%3.3d", fcHour) + ".grb2"
 
 print("prev_flnm: " + prev_flnm)
 print("curr_flnm: " + curr_flnm)
 print("outFile  : " + outFile) 

 opt = True
 opt@prev_flnm = prev_flnm
 opt@curr_flnm = curr_flnm
 opt@anHour = anHour
;opt@fcHour = fcHour
 opt@fcst_length = fcst_length
 opt@fcst_interval = 6
 opt@resolution = resolution
 opt@time_str = time_str
 opt@date_str = date_str
 opt@data_dir = data_dir
 opt@outFile = outFile
 opt@debug = debug

 gen_netcdf_file(opt, fcHour)

 date_str = get_date_str(time_str)
 dFile = "gfs." + date_str + ".nc"
 sFile = "gfs." + time_str + ".nc"

 system("cd " + data_dir + "; ln -sf " + dFile + " " + sFile)

