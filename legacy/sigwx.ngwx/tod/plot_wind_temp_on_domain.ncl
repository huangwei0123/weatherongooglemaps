;plot wind and temperature on tile.
undef("plot_wind_temp_on_domain")
procedure plot_wind_temp_on_domain(zoomLevel:integer, \
                                   lon:float, lat:float, \
                                   uu:float, vv:float, tt:float, \
                                   outDir:string, debug:logical)
begin
  ;bg_size = 7.0
  ;fg_size = 3.0
   bg_size = 5.0
   fg_size = 2.0
   resolution = 0.5d

   base_brbsize = 0.12
   base_tmpsize = 0.06
   base_nlat    = 3
   base_nlon    = 3

   factor = toint(2^zoomLevel)
   nlat = base_nlat * factor
   nlon = base_nlon * factor
   brbsize = base_brbsize / factor
   tmpsize = base_tmpsize / factor

   pixel = 256 * factor
   if(zoomLevel .eq. 0) then
      outFile = outDir + "/wind_tile_x_0_y_0_z_0.png"
   else
      outFile = outDir + "/wind_tile_" \
              + pixel + "x" + pixel + ".png"
   end if

;**********************************************
   if(debug) then
      wks_type="x11"
   else
      wks_type="png"
   end if

   wks = get_wks(pixel, pixel, wks_type, outFile)
   gsn_define_colormap(wks,"gui_default")

   fres = get_base_res(False)
   bres = get_base_res(debug)

   bres@gsnDraw  = False
   bres@gsnFrame = False
   map = gsn_csm_map(wks, bres)
   draw(map)

   set_vc_res(fres, brbsize, fg_size, 9)
   set_vc_res(bres, brbsize, bg_size, 0)

   ftxres = get_text_res(tmpsize, fg_size, 16)
   btxres = get_text_res(tmpsize, bg_size, 0)

   dxhlf = 0.5*(fres@vpWidthF - 2.0*fres@vpXF)/nlon
   dyhlf = 0.5*(fres@vpHeightF - 2.0*(1.0-fres@vpYF))/nlat

  ;Define NDC positions
   x = fspan(fres@vpXF + dxhlf, fres@vpWidthF - fres@vpXF - dxhlf, nlon)
   y = fspan((1.0 - fres@vpYF) + dyhlf, fres@vpHeightF - (1.0 - fres@vpYF) - dyhlf, nlat)

  ;Here we use this function to get variable defined with attributes.
  ;Its values will be assigned later
   lat_grd = latGlobeF(nlat, "lat", "latitude" , "degrees_north")  ; 89S -> 89N
   lon_grd = lonGlobeF(nlon, "lon", "longitude", "degrees_east" )  ; 1.5E->358.5E

  ;print(lat_grd)
  ;print(lon_grd)

  ;Convert NDC to geo-coord.
   yx = x
   yx = y(0)
   lat_yx = lon_grd
   ndctodata(map, x, yx, lon_grd, lat_yx)

   xy = y
   xy = x(0)
   lon_xy = lat_grd
   ndctodata(map, xy, y, lon_xy, lat_grd)

  ;Get u,v,t value at geo-coord.
   uu_grd = linint2_Wrap(lon, lat, uu, False, lon_grd, lat_grd, 1)
   vv_grd = linint2_Wrap(lon, lat, vv, False, lon_grd, lat_grd, 1)
   tt_grd = linint2_Wrap(lon, lat, tt, False, lon_grd, lat_grd, 1)

  ;**************************************

  ;Double-plotting to give outline/shadow effect ... 
   plot2=gsn_csm_vector_map(wks, uu_grd, vv_grd, bres) 
   plot1=gsn_csm_vector_map(wks, uu_grd, vv_grd, fres) 
   draw(wks)

   lat_tmp = lon_grd
   do k = 0, nlat - 1
      lat_tmp = lat_grd(k)
      labels = sprintf("%2.0f", tt_grd(k, :))
    
      gsn_text(wks, plot1, labels, lon_grd, lat_tmp, btxres)
      gsn_text(wks, plot1, labels, lon_grd, lat_tmp, ftxres)
   end do

   frame(wks)     ; advance the frame

   delete(wks)

   if((zoomLevel .gt. 0) .and. (.not. debug)) then
      system("$NGWX_HOME/tod/slice_domain.sh " + outDir + " " \
            + outFile + " " + zoomLevel + " wind_tile &")
   end if
end  

