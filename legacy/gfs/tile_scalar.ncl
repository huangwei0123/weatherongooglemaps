undef("tile_scalar")
procedure tile_scalar(opt:logical)
local fl_name, fl_pres, nlvls, time, tidx
begin
   print("opt@productName = " + opt@productName)
   print("opt@debug = " + opt@debug)

   if("test" .eq. opt@productName) then
       plot_a_test_tile(opt@zoomLevel, opt@tx, opt@ty, \
                        opt@wePoint, opt@nsPoint, opt@outDir, opt@debug)
       return
   end if

   fl_name = get_fl_name(opt@productName)
   fl_pres = get_fl_pressure(opt@productName)

  ;print("fl_name: " + fl_name)
  ;print("fl_pres: " + fl_pres)

   nlvls = dimsizes(fl_pres)

  ;print("opt@ncflnm: " + opt@ncflnm)
   ncFile = addfile(opt@ncflnm, "r")

  ;print(ncFile)

   time = ncFile->time
   tidx = get_fcst_index(opt@fcHour, time)

   if(tidx .lt. 0) then
      print("Time-index = " + tidx + ", which is not within the following forecast time:")
      print("Forecast time: " + time)
      print("NCL could not generate any images")
      return
   end if

   outDir = opt@outDir + "/" + opt@productName + "_tile/z_" + opt@zoomLevel
   outDir = outDir + "/t_" + opt@timestamp + "/fh_" + opt@fcHour

   if(nlvls .eq. 1) then
      print("Generate image for " + opt@productName + " at time index: " + tidx)

      if("surface_contours" .eq. opt@productName) then
         var = ncFile->slp(tidx, :, :)
      else
         var = ncFile->$opt@productName$(tidx, :, :)
      end if
   else
     ;print("fl_pres: " + fl_pres)
      flp = tostring(opt@flPressure)
      lvl = get1Dindex(fl_pres, flp)
      if(ismissing(lvl) .or. (lvl .lt. 0) .or. (lvl .ge. nlvls)) then
         print("FAILED to Generate image for " + opt@productName + " at time: " + tidx + ", level: " + lvl + ", flp: " + flp)
         return
      end if
      print("Generate image for " + opt@productName + " at time: " + tidx + ", level: " + lvl + ", flp: " + flp)
      var = ncFile->$opt@productName$(tidx, lvl, :, :)
      outDir = outDir + "/FL" + get_flight_height(flp)
   end if

   system("mkdir -p " + outDir)

   plot_a_tile(var, opt@zoomLevel, 6, \
               opt@tx, opt@ty, opt@wePoint, opt@nsPoint, \
               outDir, opt@productName, False, opt@debug)
end

