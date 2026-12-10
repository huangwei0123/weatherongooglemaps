;------------------------------------------------------------------
undef("plot_vector")
procedure plot_vector(opt:logical)
begin
   res = get_base_res(opt@debug)

   fl_name = get_fl_name(opt@productName)
   fl_pres = get_fl_pressure(opt@productName)

   nlvls = dimsizes(fl_pres)

   t_dir = opt@t_dir
   vtdir = opt@vtdir

   print("opt@ncflnm: " + opt@ncflnm)
   ncFile = addfile(opt@ncflnm, "r")

   lon = ncFile->lon
   lat = ncFile->lat
   lev = ncFile->lev
   time = ncFile->time

   tidx = get_fcst_index(opt@fcHour, time)
   levstr = tostring(lev)
   lvl = get1Dindex(levstr, opt@flPressure + "00")

   u := ncFile->u(tidx, lvl, :, :)
   v := ncFile->v(tidx, lvl, :, :)
   t := ncFile->t(tidx, lvl, :, :)

  ;printVarSummary(u)
  ;printMinMax(u, True)
  ;printVarSummary(v)
  ;printMinMax(v, True)
  ;printVarSummary(t)
  ;printMinMax(t, True)

   szl = opt@startZoomLevel
   if(szl .lt. 2) then
      szl = 2
   end if
   ezl = opt@endZoomLevel
   if(ezl .gt. 5) then
      ezl = 5
   end if

   do zl = szl, ezl
      zoomDir = opt@web_dir + "/" + opt@productName + "_tile/z_" + zl
      fcstDir = zoomDir + "/t_" + opt@time_str + "/fh_" + opt@fcHour

      if(opt@debug) then
         outFile = "debug.png"
      else
         outDir = fcstDir + "/" + fl_name(lvl)
         outFile = outDir + "/" + opt@productName + "_tile_x_0_y_0_z_2.png"

         system("mkdir -p " + outDir)
      end if

      print("fcHour = " + opt@fcHour + ", zl = " + zl + ", Pressure level = " + fl_pres(lvl))
      print("outFile = " + outFile)

      domain_vector(zl, lon, lat, u, v, t, outFile, opt@debug)

      if((.not. opt@debug) .and. (lvl .eq. 0)) then
         system("cd " + zoomDir + "; ln -sf " + fcstDir + " " + vtdir)

         if(opt@fcHour .eq. 6) then
            system("cd " + zoomDir + "; ln -sf " + fcstDir + " zt_0")
         end if
      end if
   end do
end

