;external shmNsem "$NGWX_HOME/tod/shmNsem/nclShmSem.so"
;external shmNsem "/usr/local/lib/nclShmSem.so"
 external shmNsem "shmNsem/nclShmSem.so"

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
 
 if(.not.isdefined("nameLog")) then
    nameLog="/tmp/nclserver"
 end if

 if(.not.isdefined("debug")) then 
    debug = False
 end if

 if(.not.isdefined("shm_id")) then 
    shm_id = 123456
 end if

 stop_shmNsem = False
;shmNsem::start_semNshm()
 shmNsem::start_semNshm_withID(shm_id)

 addpos = shmNsem::add_machine()

 opt = True
 opt@ctx = 0
 opt@cty = 0
 opt@maxX = 1
 opt@maxY = 1
 opt@zoomLevel = 6
 opt@productName = "wind_tile"
 opt@fcHour = 06
 opt@flPressure = "500"
 opt@ncFile180 = ncFile180
 opt@outDir = "/home/whuang/gm/images/z_8"
 opt@pid = shmNsem::getpid()
 opt@req = -1

 plot_empty_image(1, 1, opt@outDir + "/empty.png")

 res = get_base_res(False)

 lat = file180->lat
 lon = file180->lon
 time = file180->time
 uvt = get_plot_var(res, file180, opt@productName, idxTime, opt@flPressure)
 uu = uvt[0]
 vv = uvt[1]
 tt = uvt[2]
 plot_var = tt

;print(lat)
;print(lon)
;print(time)

 idxTime=get1Dindex(time, opt@fcHour)
 opt@ctx = tilesize/2
 opt@cty = tilesize/2

 prev_opt = opt
 wait_request = True
 keep_going = True
 count = 0

;print("Start NCL, Count " + count)

 do while(keep_going)
    count = count + 1
    xs := shmNsem::get_a_request()
   ;print("Count " + count + ": " + xs)    

    if((strlen(xs) .eq. 0) .or. (xs .eq. "")) then     
       if(wait_request) then
          sleep(1)
          continue
       end if

       newtile_idx := shmNsem::get_nearby_tile(opt@ctx, opt@cty, tile)
      ;print("newtile_idx = " + newtile_idx)
       opt@ctx = newtile_idx(1)
       opt@cty = newtile_idx(0)

       if((opt@ctx .lt. 0) .or. (opt@cty .lt. 0)) then
          keep_going = False
          break
       end if

      ;print("Voluntary working on tile: (" + opt@ctx + ", " + opt@cty + ")")

       plot_it(plot_var, res, opt, \
               lon, lat, uu, vv, tt, \
               wePoint, nsPoint, debug)

       if(opt@zoomLevel .ge. 6) then
          tile(opt@cty, opt@ctx) = 1h
       else
          tile(opt@cty, opt@ctx) = 0h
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

   ;print("Process request: " + xs)
     
    parseRequest(xs, opt)

    opt@outDir = "/home/whuang/gm/images/z_" + opt@zoomLevel

   ;print(opt)

   ;print("opt@req = " + opt@req)

    req_id = shmNsem::set_req_busy(opt@req)

   ;print("req_id = " + req_id)

    req_status = shmNsem::get_req_status(req_id)
   
   ;print("req_status = " + req_status)

    if(0h .eq. tile(opt@cty, opt@ctx)) then
       if((prev_opt@productName .ne. opt@productName) .or. \
          (prev_opt@flPressure .ne. opt@flPressure) .or. \
          (prev_opt@fcHour .ne. opt@fcHour)) then
          idxTime=get1Dindex(time, opt@fcHour)
          if("wind_tile" .eq. opt@productName) then
             uvt := get_plot_var(res, file180, opt@productName, idxTime, opt@flPressure)
             uu := uvt[0]
             vv := uvt[1]
             tt := uvt[2]
          else
             plot_var = get_plot_var(res, file180, opt@productName, idxTime, opt@flPressure)
          end if

          prev_opt = opt
          tile = 0h
       end if
       
       plot_it(plot_var, res, opt, \
               lon, lat, uu, vv, tt, \
               wePoint, nsPoint, debug)

       if(opt@zoomLevel .ge. 6) then
          tile(opt@cty, opt@ctx) = 1h
       end if
    end if

    shmNsem::set_req_done(req_id)

    req_status = shmNsem::get_req_status(req_id)
   
   ;print("req_status = " + req_status)

    wait_request = False
 end do 

 rempos = shmNsem::remove_machine()

 if(stop_shmNsem) then
    shmNsem::stop_semNshm()
 end if

