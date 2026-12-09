;--------------------------------------------------------------------------------------
;Plot wind vector, and temperature
;--------------------------------------------------------------------------------------
undef("tile_vector")
procedure tile_vector(opt:logical)
local baseZoomLevel, bg_size, fg_size, resolution, base_brbsize, base_tmpsize, \
      base_nlat, base_nlon, factor, nlat,  nlon, brbsize, tmpsize, pixel, outFile
begin
   baseZoomLevel = 6
   if(opt@zoomLevel .le. baseZoomLevel) then
      factor = 1
   else
      factor = toint(2^(opt@zoomLevel - baseZoomLevel))
   end if

   bg_size = 5.0
   fg_size = 2.0
   resolution = 0.5d

   base_brbsize = 0.10
   base_tmpsize = 0.05

   base_nlat = 3
   base_nlon = 3

   nlat = base_nlat * factor
   nlon = base_nlon * factor
   brbsize = base_brbsize / factor
   tmpsize = base_tmpsize / factor

   tx = opt@tx/factor
   ty = opt@ty/factor
   pixel = 256*factor

   flp = tostring(opt@flPressure)
   outDir = opt@outDir + "/wind_tile/z_" + opt@zoomLevel
   outDir = outDir + "/t_" + opt@timestamp + "/fh_" + opt@fcHour
   outDir = outDir + "/FL" + get_flight_height(flp)
   outFile = outDir + "/wind_tile_x_" + opt@tx \
           + "_y_" + opt@ty + "_z_" + opt@zoomLevel + ".png"

   system("mkdir -p " + outDir)

  ;outFile = opt@outDir + "/wind_tile_x_" + opt@tx \
  ;        + "_y_" + opt@ty + "_z_" + opt@zoomLevel + ".png"

   print("outFile = " + outFile)

   if(fileexists(outFile)) then
      fileinfo = systemfunc("ls -l " + outFile)
      filesize = toint(str_get_field(fileinfo, 5, " "))
      if(filesize .gt. 350) then
         return
      end if
   end if

   if(debug) then
      wks_type="x11"
   else
      if(opt@zoomLevel .le. baseZoomLevel) then
         wks_type="png"
      else
         set_split_info(baseZoomLevel, opt@zoomLevel, tx, ty, 1)
         wks_type="qt"
      end if
   end if

   wks = get_wks(pixel, pixel, wks_type, outFile)
  ;gsn_define_colormap(wks,"gui_default")
   gsn_define_colormap(wks,"BlGrYeOrReVi200")

   fres = get_base_res(False)
   bres = get_base_res(debug)

   if(opt@zoomLevel .lt. baseZoomLevel) then
      my_nsPoint = get_nsPoint(opt@zoomLevel)
      my_wePoint = get_wePoint(opt@zoomLevel)

      set_plot_region(fres, my_wePoint, my_nsPoint, tx, ty)
      set_plot_region(bres, my_wePoint, my_nsPoint, tx, ty)
   else
      if(opt@zoomLevel .gt. 10) then
         print("This NCL script is designed to plot zoomLevel less than 10.")
         print("But you have set zoomLevel: " + opt@zoomLevel)
         print("Quit without generating any images.")
         return
      end if

      set_plot_region(fres, opt@wePoint, opt@nsPoint, tx, ty)
      set_plot_region(bres, opt@wePoint, opt@nsPoint, tx, ty)
   end if

   bres@gsnDraw  = False
   bres@gsnFrame = False
   map = gsn_csm_map(wks, bres)
   draw(map)

  ;The right color
   set_vc_res(fres, brbsize, fg_size, "green")
   set_vc_res(bres, brbsize, bg_size, "black")

  ;For test purpose.
  ;set_vc_res(fres, brbsize, fg_size, "yellow")
  ;set_vc_res(bres, brbsize, bg_size, "black")

   fres@gsnAddCyclic = False
   bres@gsnAddCyclic = False

  ;The right color
   ftxres = get_text_res(tmpsize, fg_size, "gold")
   btxres = get_text_res(tmpsize, bg_size, "black")

  ;For test purpose
  ;ftxres = get_text_res(tmpsize, fg_size, "Cyan")
  ;btxres = get_text_res(tmpsize, bg_size, "black")

   dxhlf = 0.5*(bres@vpWidthF - 2.0*bres@vpXF)/nlon
   dyhlf = 0.5*(bres@vpHeightF - 2.0*(1.0-bres@vpYF))/nlat

  ;Define NDC positions
   x := fspan(bres@vpXF + dxhlf, bres@vpWidthF - bres@vpXF - dxhlf, nlon)
   y := fspan((1.0 - bres@vpYF) + dyhlf, bres@vpHeightF - (1.0 - bres@vpYF) - dyhlf, nlat)

  ;Here we use this function to get variable defined with attributes.
  ;Its values will be assigned later
   lat_grd := latGlobeF(nlat, "lat", "latitude" , "degrees_north")  ; 89S -> 89N
   lon_grd := lonGlobeF(nlon, "lon", "longitude", "degrees_east" )  ; 1.5E->358.5E

  ;print(lat_grd)
  ;print(lon_grd)

  ;Convert NDC to geo-coord.
   yx := x
   yx = y(0)
   lat_yx := lon_grd
   ndctodata(map, x, yx, lon_grd, lat_yx)

   xy := y
   xy = x(0)
   lon_xy := lat_grd
   ndctodata(map, xy, y, lon_xy, lat_grd)

   print("opt@ncflnm: " + opt@ncflnm)
   ncFile = addfile(opt@ncflnm, "r")

   lon = ncFile->lon
   lat = ncFile->lat
   lev = ncFile->lev

   time = ncFile->time
   tidx = get_fcst_index(opt@fcHour, time)

   if(tidx .lt. 0) then
      print("Time-index = " + tidx + ", which is not within the following forecast time:")
      print("Forecast time: " + time)
      print("NCL could not generate any images")
      return
   else
      print("Generate image for " + opt@productName + " at time index: " + tidx)
   end if

   levstr = tostring(lev)
   lvl = get1Dindex(levstr, opt@flPressure + "00")

   if(ismissing(lvl) .or. (lvl .lt. 0)) then
      print("flPressure = " + opt@flPressure + " is not within the data levels:")
      print("data levels: " + lev)
      print("NCL could not generate any images")
      return
   else
      print("Generate image for " + opt@productName + " at pressure: " + opt@flPressure)
   end if

   uu = ncFile->u(tidx, lvl, :, :)
   vv = ncFile->v(tidx, lvl, :, :)
   tt = ncFile->t(tidx, lvl, :, :)

  ;print("lon = " + lon)
  ;print("lon_grd = " + lon_grd)
   if((opt@zoomLevel .gt. 7) .and. (lon_grd(nlon-1) .gt. 179.0)) then
      uu = lonFlip(uu)
      vv = lonFlip(vv)
      tt = lonFlip(tt)
      lon = lonFlip(lon)
      lon = where(lon .lt. 0.0, lon+360.0, lon)
     ;print("lon = " + lon)
   end if
	
   uu_grd := linint2_Wrap(lon, lat, uu, False, lon_grd, lat_grd, 1)
   vv_grd := linint2_Wrap(lon, lat, vv, False, lon_grd, lat_grd, 1)
   tt_grd := linint2_Wrap(lon, lat, tt, False, lon_grd, lat_grd, 1)
   tt_grd = tt_grd - 273.15

  ;Double-plotting to give outline/shadow effect ... 
   plotb = gsn_csm_vector_map(wks, uu_grd, vv_grd, bres) 
   plotf = gsn_csm_vector_map(wks, uu_grd, vv_grd, fres) 
   draw(wks)

   lat_tmp := lon_grd
   do k = 0, nlat - 1
      lat_tmp = lat_grd(k)
      labels = sprintf("%3.0f", tt_grd(k, :))
    
      gsn_text(wks, plotb, labels, lon_grd, lat_tmp, btxres)
      gsn_text(wks, plotf, labels, lon_grd, lat_tmp, ftxres)
   end do

   frame(wks)     ; advance the frame

   delete([/wks, map, fres, bres, ftxres, btxres, plotf, plotb, labels/])
end  

