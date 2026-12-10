;------------------------------------------------------------------
undef("plot_scalar")
procedure plot_scalar(opt:logical)
begin
   res = get_base_res(opt@debug)
   res@gsnAddCyclic = True

   set_plot_res(opt@productName, res)

   fl_name = get_fl_name(opt@productName)
   fl_pres = get_fl_pressure(opt@productName)

  ;print("fl_name: " + fl_name)
  ;print("fl_pres: " + fl_pres)

   nlvls = dimsizes(fl_pres)

   t_dir = opt@t_dir
   vtdir = opt@vtdir

   print("opt@ncflnm: " + opt@ncflnm)
   ncFile = addfile(opt@ncflnm, "r")

  ;print(ncFile)

   time = ncFile->time
   tidx = get_fcst_index(opt@fcHour, time)

   if(tidx .lt. 0) then
      print("Time-index = " + tidx + ", which is not within the following forecast time:")
      print(opt@fcHour)
      print(time)
      print("NCL could not generate any images")
      return
   else
      print("Generate image for " + opt@productName + " at time index: " + tidx)
   end if

   if(nlvls .eq. 1) then
      if(opt@productName .eq. "surface_contours") then
         plot_var = ncFile->slp(tidx, :, :)
        ;printVarSummary(plot_var)
        ;printMinMax(plot_var, True)
      else
         plot_var = ncFile->$opt@productName$(tidx, :, :)
      end if
      lvl = 0
   else
      lev = ncFile->lev
      levstr = tostring(lev)
      lvl = get1Dindex(levstr, opt@flPressure + "00")
      var = ncFile->$opt@productName$(tidx, lvl, :, :)
      plot_var = get_scaled_plot_var(var, opt@productName)
   end if

  ;printVarSummary(plot_var)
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
         if(nlvls .eq. 1) then
            outDir = fcstDir
         else
            outDir = fcstDir + "/" + fl_name(lvl)
         end if

         system("mkdir -p " + outDir)

         outFile = outDir + "/" + opt@productName + "_tile_x_0_y_0_z_" + zl + ".png"

        ;print("fcHour  = " + opt@fcHour + ", zl = " + zl + ", Pressure level = " + fl_pres(lvl))
        ;print("web_dir = " + opt@web_dir)
        ;print("zoomDir = " + zoomDir)
        ;print("fcstDir = " + fcstDir)
        ;print("outDir  = " + outDir)
         print("outFile = " + outFile)
      end if

      if("surface_contours" .eq. opt@productName) then
         set_cn_line_res4zoom(res, zl, 900.0, 1100.0)
      end if

      factor = toint(2^zl)
      pixel = 256*factor

      if(opt@debug) then
         wks := get_wks(pixel, pixel, "x11", "debug")
        ;wks := get_wks(pixel, pixel, "png", productName + "_z_" + zl)
      else
        ;wks = get_wks(pixel, pixel, "png", productName + "_z_" + zl)
         set_split_info(0, zl, 0, 0, 1)
         wks := get_wks(pixel, pixel, "qt", outFile)
      end if

      plot := gsn_csm_contour_map(wks, plot_var, res)

      if((.not. opt@debug) .and. (lvl .eq. 0)) then
         system("cd " + zoomDir + "; ln -sf " + fcstDir + " " + vtdir)
         if(opt@fcHour .eq. 6) then
            system("cd " + zoomDir + "; ln -sf " + fcstDir + " zt_0")
         end if
      end if
   end do
end

