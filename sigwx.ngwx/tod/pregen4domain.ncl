;------------------------------------------------------------------
;Load shared library
 external shmNsem "/usr/local/lib/nclShmSem.so"

;Load local functions
 load "$NGWX_HOME/tod/res.ncl"
 load "$NGWX_HOME/tod/utils.ncl"
 load "$NGWX_HOME/tod/tileshelp.ncl"
 load "$NGWX_HOME/tod/parseRequest.ncl"
 load "$NGWX_HOME/tod/get_plot_var.ncl"
 load "$NGWX_HOME/tod/plot_a_domain.ncl"
 load "$NGWX_HOME/tod/plot_a_tile.ncl"
 load "$NGWX_HOME/tod/plot_wind_temp_on_domain.ncl"
 load "$NGWX_HOME/tod/plot_wind_temp_on_tile.ncl"
 load "$NGWX_HOME/tod/plot_it.ncl"

;------------------------------------------------------------------
 idxTime=0

 if(isdefined("ncFile180")) then
    file180 = addfile("$NGWX_CACHE/gfs_nc_data/"+ncFile180, "r")
 else
    ncFile180 = "gfs.0p50.r1438689600.rr.nc"
    file180 = addfile("/home/whuang/data/"+ncFile180, "r")
 end if

 if(.not. isdefined("zoomLevel")) then 
    zoomLevel = 2
 end if

 if(.not. isdefined("debug")) then 
    debug = False
 end if
 
 if(.not. isdefined("fcHour")) then
    fcHour      = 06
 end if

 if(.not. isdefined("flPressure")) then
    flPressure  = "500"
 end if

 if(.not. isdefined("outDir")) then
    outDir      = "."
 end if

 lat = file180->lat
 lon = file180->lon
 time = file180->time

;print(lat)
;print(lon)
;print(time)

 if(.not. isdefined("productName")) then
    productName = "wind_tile"
 end if

 res = get_base_res(debug)

 idxTime=get1Dindex(time, fcHour)

 if("wind_tile" .eq. productName) then
    uvt := get_plot_var(res, file180, productName, idxTime, flPressure)
    uu := uvt[0]
    vv := uvt[1]
    tt := uvt[2]
    plot_var = tt
 else
    plot_var = get_plot_var(res, file180, productName, idxTime, flPressure)
    uu = 0.0
    vv = 0.0
    tt = 0.0
 end if

 wePoint = 0.0
 nsPoint = 0.0

 opt = True
 opt@ctx = 0
 opt@cty = 0
 opt@maxX = 1
 opt@maxY = 1
 opt@zoomLevel = zoomLevel
 opt@productName = productName
 opt@fcHour = fcHour
 opt@flPressure = flPressure
 opt@ncFile180 = ncFile180
 opt@outDir = outDir
 opt@pid = 123456

 plot_it(plot_var, res, opt, \
         lon, lat, uu, vv, tt, \
         wePoint, nsPoint, debug)

