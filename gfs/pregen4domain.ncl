;---------------------------------------------------------------------------
 external EXT_LIB "/Users/weihuang/gm/gfs/gtg.so"
;---------------------------------------------------------------------------
 load "$GTG_HOME/date_utils.ncl"
 load "$GTG_HOME/wxtiles_utils.ncl"
 load "$GTG_HOME/wxtiles_resource.ncl"
 load "$GTG_HOME/gtg_utils.ncl"
 load "$GTG_HOME/domain_vector.ncl"
 load "$GTG_HOME/plot_scalar.ncl"
 load "$GTG_HOME/plot_vector.ncl"
;------------------------------------------------------------------

 if(.not. isdefined("productName")) then
    productName = "precip"
 end if
 
 if(.not. isdefined("fcHour")) then
    fcHour = 06
 end if
 
 if(.not. isdefined("flPressure")) then
    flPressure = "500"
 end if

 if(.not. isdefined("startZoomLevel")) then 
    startZoomLevel = 2
 end if

 if(.not. isdefined("endZoomLevel")) then 
    endZoomLevel = 2
 end if
 
 if(isdefined("date_str")) then 
    timestamp = datestr2timestamp(date_str)
 else
    timestamp = get_timestamp()
    date_str = get_date_str(timestamp)
 end if

 time_str = tostring(toint64(timestamp))

 t_dir = "t_" + timestamp
 vtdir = "vt_" + tostring(toint64(timestamp) + fcHour * 3600)
 if(.not. isdefined("data_dir")) then
    data_dir = "/Users/weihuang/scratch/data"
 end if

 if(.not. isdefined("web_dir")) then
    web_dir = "/opt/ngwx/published-tiles"
 end if

 if(.not. isdefined("debug")) then 
    debug = False
 end if

 ncflnm = data_dir + "/gfs." + date_str + ".nc"
 
 print("ncflnm: " + ncflnm)

 opt                = True
 opt@productName    = productName
 opt@flPressure     = flPressure
 opt@startZoomLevel = startZoomLevel
 opt@endZoomLevel   = endZoomLevel
 opt@time_str       = time_str
 opt@web_dir        = web_dir
 opt@data_dir       = data_dir
 opt@ncflnm         = ncflnm
 opt@fcHour         = fcHour
 opt@debug          = debug
 opt@t_dir          = t_dir
 opt@vtdir          = vtdir

;update_keys(web_dir, productName)
;remove_old_tiles(time_str, web_dir)

 if("wind" .eq. productName) then
    plot_vector(opt)
 else
    plot_scalar(opt)
 end if

