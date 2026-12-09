;------------------------------------------------------------------
;Load local scripts.
 load "/Users/weihuang/gm/gfs/tod_utils.ncl"
 load "/Users/weihuang/gm/gfs/date_utils.ncl"
 load "/Users/weihuang/gm/gfs/wxtiles_utils.ncl"
 load "/Users/weihuang/gm/gfs/wxtiles_resource.ncl"
 load "/Users/weihuang/gm/gfs/domain_vector.ncl"
 load "/Users/weihuang/gm/gfs/plot_a_tile.ncl"
 load "/Users/weihuang/gm/gfs/plot_test_tile.ncl"
 load "/Users/weihuang/gm/gfs/plot_scalar.ncl"
 load "/Users/weihuang/gm/gfs/tile_scalar.ncl"
 load "/Users/weihuang/gm/gfs/plot_vector.ncl"
 load "/Users/weihuang/gm/gfs/tile_vector.ncl"
 load "/Users/weihuang/gm/gfs/plot_tod.ncl"
 load "/Users/weihuang/gm/gfs/gen_heatmap.ncl"

;------------------------------------------------------------------
;Set seeds (suggested, NOT required)
 random_setallseed(36484749, 9494848)
;------------------------------------------------------------------

 maximum_live_time = 120
 startTime = get_wall_time()

 if(.not. isdefined("debug")) then 
    debug = False
 end if

 if(.not. isdefined("data_dir")) then
    data_dir = "/Users/weihuang/scratch/data"
 end if

 if(.not. isdefined("web_dir")) then
   ;web_dir = "/opt/ngwx/published-tiles"
    web_dir = "/Users/weihuang/scratch/images"
 end if

 if(isdefined("shmID")) then 
    start_semNshm_withID(toint(shmID))
 else
   ;start_semNshm()
    start_semNshm_withID(140425934)
 end if

;addpos = add_process()
 print("addpos = add_process()")

 opt             = True
 opt@tx          = 32
 opt@ty          = 32
 opt@productName = "unknown"
 opt@fcHour      = 06
 opt@flPressure  = "500"
 opt@ncflnm      = "undefined"
 opt@zoomLevel   = 6
 opt@web_dir     = web_dir
 opt@data_dir    = data_dir
 opt@outDir      = web_dir
 opt@debug       = debug

 set_tile_points(6, opt)

;plot_empty_image(1, 1, opt@outDir + "/empty.png")
;if(isdefined("ncflnm")) then
;   opt@ncflnm = ncflnm
;end if

 prev_opt = opt
 wait_request = True
 keep_going = True

 if(debug) then
    count = 0

    print("Start NCL, Count " + count)
 end if

 numb_procd_requests = add_ncl_instance()

 do while(keep_going)
    req := get_a_request(numb_procd_requests)
   ;print("numb_procd_requests: " + numb_procd_requests)

    last_Time = get_wall_time() - startTime

    if(debug) then
       count = count + 1

       print("numb_procd_requests: " + numb_procd_requests)
       print("req: " + req)

       print("Count " + count \
           + ", waiting: " + last_Time \
           + ", maximum_live_time: " + maximum_live_time)
    end if

    if(last_Time .gt. maximum_live_time) then
       print("NCL has been idling for " + last_Time + ", self-terminated here.")
       keep_going = False
       break
    end if

   ;checkNbalance_work_load()

    plot_success = plot_tod(opt, req, startTime)

    if(numb_procd_requests .ge. 10) then
       save_processed_requests("heat_map.nc")
    end if

    if(plot_success) then
       startTime = get_wall_time()
       continue
    else
       set_new_tile(req)

       plot_success = plot_tod(opt, req, startTime)

       usleep(100000)
    end if  
 end do 

 print("ncl exit with wait_request = " + wait_request + ", keep_going = " + keep_going)
 print("    the last opt@productName: " + opt@productName)
 print("    the last opt@tx: " + opt@tx + ", opt@ty = " + opt@ty)

 stop_semNshm()

