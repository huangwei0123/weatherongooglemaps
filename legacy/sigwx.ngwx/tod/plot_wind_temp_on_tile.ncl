;-----------------------------------------------------------------------------------------------
undef("plot_wind_temp_on_tile")
procedure plot_wind_temp_on_tile(zoomLevel:integer, \
                                 lon:float, lat:float, \
                                 uu:float, vv:float, tt:float, \
                                 xStart:integer, yStart:integer, \
                                 wePoint:float, nsPoint:float, \
                                 outDir:string, debug:logical)
begin
   print("Plot a tile for zoomLevel: " + zoomLevel \
       + ", at xStart: " + xStart + ", yStart: " + yStart + ", outDir: " + outDir)

   baseZoomLevel = 6
   if(zoomLevel .lt. baseZoomLevel) then
      print("This NCL script is designed to plot zoomLevel greater than " + baseZoomLevel + ".")
      print("But you have set zoomLevel: " + zoomLevel)
      print("Quit without generating any images.")
      return
   end if

  ;bg_size = 7.0
  ;fg_size = 3.0
   bg_size = 5.0
   fg_size = 2.0
   resolution = 0.5d

   base_brbsize = 0.12
   base_tmpsize = 0.06
   base_nlat    = 3
   base_nlon    = 3

   pid = shmNsem::getpid()
   totalYtiles = toint(2^baseZoomLevel)
   yTilePos = totalYtiles - 1 - yStart
   do zl = 9, baseZoomLevel, 1
      factor = toint(2^(zl-baseZoomLevel))
      nlat = base_nlat * factor
      nlon = base_nlon * factor
      brbsize = base_brbsize / factor
      tmpsize = base_tmpsize / factor

      pixel = toint(256*2^(zl - baseZoomLevel))

      if(zl .eq. baseZoomLevel) then
        ;wind_tile_x_113_y_22_z_7.png
         outFile = outDir + "/wind_tile_x_" + xStart + "_y_" + yTilePos + "_z_" + zl + ".png"
      else
         outFile = outDir + "/wind_tile_" \
                 + xStart + "_" + yTilePos + "_" + pixel + "x" + pixel + ".png"
      end if

      if(debug) then
         wks_type="x11"
      else
         wks_type="png"
      end if
      wks = get_wks(pixel, pixel, wks_type, outFile)
      gsn_define_colormap(wks,"gui_default")

      fres = get_base_res(False)
      bres = get_base_res(debug)

      set_plot_region(fres, wePoint, nsPoint, xStart, yStart)
      set_plot_region(bres, wePoint, nsPoint, xStart, yStart)

      bres@gsnDraw  = False
      bres@gsnFrame = False
     ;bres@gsnAddCyclic = False
      map = gsn_csm_map(wks, bres)
      draw(map)

      set_vc_res(fres, brbsize, fg_size, 9)
      set_vc_res(bres, brbsize, bg_size, 0)

      fres@gsnAddCyclic = False
      bres@gsnAddCyclic = False

      ftxres = get_text_res(tmpsize, fg_size, 16)
      btxres = get_text_res(tmpsize, bg_size, 0)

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

     ;Get u,v,t value at geo-coord.
      uu_grd := linint2_Wrap(lon, lat, uu, False, lon_grd, lat_grd, 1)
      vv_grd := linint2_Wrap(lon, lat, vv, False, lon_grd, lat_grd, 1)
      tt_grd := linint2_Wrap(lon, lat, tt, False, lon_grd, lat_grd, 1)

     ;Double-plotting to give outline/shadow effect ... 
      plotb = gsn_csm_vector_map(wks, uu_grd, vv_grd, bres) 
      plotf = gsn_csm_vector_map(wks, uu_grd, vv_grd, fres) 
      draw(wks)

      lat_tmp := lon_grd
      do k = 0, nlat - 1
         lat_tmp = lat_grd(k)
         labels = sprintf("%2.0f", tt_grd(k, :))
       
         gsn_text(wks, plotb, labels, lon_grd, lat_tmp, btxres)
         gsn_text(wks, plotf, labels, lon_grd, lat_tmp, ftxres)
      end do

      frame(wks)     ; advance the frame

      delete([/wks, map, fres, bres, ftxres, btxres, plotf, plotb, labels/])

      cmd = "$NGWX_HOME/tod/slice_tile.sh " + outDir + " " + outFile + " "
      cmd = cmd + zl + " " + xStart + " " + yTilePos + " wind_tile " + pid + " &"
      system(cmd)
   end do
end  

