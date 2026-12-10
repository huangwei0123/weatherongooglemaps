;------------------------------------------------------------------
;external shmNsem "$NGWX_HOME/tod/shmNsem/nclShmSem.so"
;external shmNsem "/usr/local/lib/nclShmSem.so"
;external shmNsem "shmNsem/nclShmSem.so"

 load "$GTG_HOME/tod_utils.ncl"
 load "$GTG_HOME/date_utils.ncl"
 load "$GTG_HOME/wxtiles_utils.ncl"
 load "$GTG_HOME/wxtiles_resource.ncl"
 load "$GTG_HOME/domain_vector.ncl"
 load "$GTG_HOME/plot_a_tile.ncl"
 load "$GTG_HOME/plot_test_tile.ncl"
 load "$GTG_HOME/plot_scalar.ncl"
 load "$GTG_HOME/tile_scalar.ncl"
 load "$GTG_HOME/plot_vector.ncl"
 load "$GTG_HOME/tile_vector.ncl"

;------------------------------------------------------------------

 if(.not. isdefined("ncFilename")) then
    ncFilename = "gfs.2016071212.nc"
 end if
 
 if(.not. isdefined("zoomLevel")) then
    zoomLevel = 8
 end if

 if(.not. isdefined("debug")) then
    debug = True
   ;debug = False
 end if

 if(.not. isdefined("date_str")) then
    date_str = "2016071212"
 end if

 if(.not. isdefined("fcHour")) then
    fcHour = 60
 end if

 if(.not. isdefined("flPressure")) then
    flPressure  = "300"
 end if

 if(.not. isdefined("outDir")) then
    outDir = "/Users/weihuang/scratch/images"
 end if

 if(.not. isdefined("productName")) then
    productName = "EDR"
 end if

 if(.not. isdefined("tx")) then
    tx = 3
 end if

 if(.not. isdefined("ty")) then
    ty = 6
 end if

 if(.not. isdefined("data_dir")) then
    data_dir = "/Users/weihuang/scratch/data"
 end if

 if(.not. isdefined("anHour")) then
    anHour = 12
 end if

 if(.not. isdefined("web_dir")) then
   ;web_dir = "/opt/ngwx/published-tiles/" + productName + "_tile"
   ;system("mkdir -p " + web_dir)
    web_dir = "/Users/weihuang/scratch/images"
 end if

 ncflnm = data_dir + "/gfs." + date_str + ".nc"

 print("ncflnm: " + ncflnm)

 opt = True
 opt@tx = tx
 opt@ty = ty
 opt@zoomLevel = zoomLevel
 opt@productName = productName
 opt@fcHour = fcHour
 opt@flPressure = flPressure
 opt@ncflnm = ncflnm
 opt@web_dir = web_dir
 opt@data_dir = data_dir
 opt@timestamp = datestring2timestamp(date_str)
 opt@outDir = web_dir
 opt@debug = debug
 opt@pid = 0
 opt@req = -1

 set_tile_points(6, opt)

;plot_empty_image(1, 1, opt@outDir + "/empty.png")

 if("wind" .eq. opt@productName) then
    if(zoomLevel .lt. 6) then
       plot_vector(opt)
    else
       tile_vector(opt)
    end if
 else
    if(zoomLevel .lt. 6) then
       plot_scalar(opt)
    else
       tile_scalar(opt)
    end if
 end if

