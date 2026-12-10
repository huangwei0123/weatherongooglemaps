;load "$NGWX_HOME/modules/res.ncl"
;load "$NGWX_HOME/modules/tileshelp.ncl"

 external shmNsem "$NGWX_HOME/tod/shmNsem/nclShmSem.so"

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

 baseZoomLevel = 6
 zoomLevel = 6
 tilesize = toint(2^baseZoomLevel)
 tile = new((/tilesize, tilesize/), short)
 tile = 0h
 ctx = tilesize/2
 cty = tilesize/2
 idxTime=0
 nsPoint = new((/tilesize + 1/), float)
 wePoint = new((/tilesize + 1/), float)

 xStart = tilesize/2
 do yStart = 0, tilesize - 1
    NWPoint=tile2latlon(baseZoomLevel,xStart,yStart,0)
    nsPoint(yStart) = tofloat(NWPoint(0))
 end do

 yStart = tilesize/2
 do xStart = 0, tilesize - 1
    NWPoint=tile2latlon(baseZoomLevel,xStart,yStart,0)
    wePoint(xStart) = tofloat(NWPoint(1))
 end do

 nsPoint(tilesize) = -nsPoint(0)
 wePoint(tilesize) = -wePoint(0)

;print("nsPoint = " + nsPoint)
;print("wePoint = " + wePoint)

 if(isdefined("ncFile180")) then
    file180 = addfile("$NGWX_CACHE/gfs_nc_data/"+ncFile180, "r")
 else
    ncFile180 = "gfs.0p50.r1438689600.rr.nc"
    file180 = addfile("/home/whuang/data/"+ncFile180, "r")
 end if

 stop_shmNsem = False
 shmNsem::start_semNshm()
 
 if(.not.isdefined("nameLog")) then
    nameLog="/tmp/nclserver"
 end if

 if(.not.isdefined("debug")) then 
    debug = False
 end if

 if(.not.isdefined("id")) then 
    id = 1
 end if

 productName = "wind_tile"
 fcHour      = 06
 flPressure  = "500"
 outDir      = "/home/whuang/gm/images"

 plot_empty_image(1, 1, outDir + "/empty.png")

 res = get_base_res(False)

 lat = file180->lat
 lon = file180->lon
 time = file180->time
 uvt = get_plot_var(res, file180, productName, idxTime, flPressure)
 uu = uvt[0]
 vv = uvt[1]
 tt = uvt[2]
 plot_var = tt

;print(lat)
;print(lon)
;print(time)

 idxTime=get1Dindex(time, fcHour)
 prev_productName = productName
 prev_fcHour = fcHour
 prev_flPressure = flPressure

 wait_request = True
 keep_going = True
 count = 0

 do while(keep_going)
    count = count + 1
    xs := shmNsem::get_a_request()
   ;print("Count " + count + ": " + xs)    

    if((strlen(xs) .eq. 0) .or. (xs .eq. "")) then     
       if(wait_request) then
          sleep(1)
          continue
       end if

       newtile_idx := shmNsem::get_nearby_tile(ctx, cty, tile)
      ;print("newtile_idx = " + newtile_idx)
       ctx = newtile_idx(1)
       cty = newtile_idx(0)

       if((ctx .lt. 0) .or. (cty .lt. 0)) then
          keep_going = False
          break
       end if

      ;print("Voluntary working on tile: (" + ctx + ", " + cty + ")")

       plot_it(zoomLevel, plot_var, productName, res, \
               lon, lat, uu, vv, tt, \
               ctx, cty, wePoint, nsPoint, \
               outDir, debug)

       if(zoomLevel .ge. 6) then
          tile(cty, ctx) = 1h
       else
          tile(cty, ctx) = 0h
       end if
       continue   
    end if  

    if(xs .eq. "stop") then
       keep_going = False
       break
    end if

    if(xs .eq. "stop_all") then
       keep_going = False
       stop_shmNsem = True
       break
    end if

    print("Process request: " + xs)
     
    parseRequest(xs, productName, ctx, cty, zoomLevel, fcHour, \
                 flPressure, ncFile180, outDir)

    if(0h .eq. tile(cty, ctx)) then
       if((prev_productName .ne. productName) .or. \
          (prev_flPressure .ne. flPressure) .or. \
          (prev_fcHour .ne. fcHour)) then
          idxTime=get1Dindex(time, fcHour)
          if("wind_tile" .eq. productName) then
             uvt := get_plot_var(res, file180, productName, idxTime, flPressure)
             uu := uvt[0]
             vv := uvt[1]
             tt := uvt[2]
          else
             plot_var = get_plot_var(res, file180, productName, idxTime, flPressure)
          end if

          prev_productName = productName
          prev_flPressure = flPressure
          prev_fcHour = fcHour
       end if

       plot_it(zoomLevel, plot_var, productName, res, \
               lon, lat, uu, vv, tt, \
               ctx, cty, wePoint, nsPoint, \
               outDir, debug)

       if(zoomLevel .ge. 6) then
          tile(cty, ctx) = 1h
       else
          tile(cty, ctx) = 0h
       end if
    end if

    wait_request = False
 end do 

 if(stop_shmNsem) then
    shmNsem::stop_semNshm()
 end if

