;Load util functions
;load "./res.ncl"
;load "./utils.ncl"

undef("plot_wind_temp_on_tile")
procedure plot_wind_temp_on_domain(zoomLevel:integer, \
                                   lon:float, lat:float, \
                                   uu:float, vv:float, tt:float, \
                                   outDir:string, debug:logical)
begin
   bg_size = 7.0
   fg_size = 3.0
   resolution = 0.5d

  ;base_brbsize = 0.20
  ;base_tmpsize = 0.10
   base_brbsize = 0.16
   base_tmpsize = 0.08
   base_nlat    = 3
   base_nlon    = 3

   factor = toint(2^zoomLevel)
   nlat = base_nlat * factor
   nlon = base_nlon * factor
   brbsize = base_brbsize / factor
   tmpsize = base_tmpsize / factor

   pixel = 256 * factor
   if(zoomLevel .eq. 0) then
      outFile = outDir + "/z_0/tile_0_0.png"
   else
      outFile = outDir + "/z_" + zoomLevel \
              + "/z_0_" + pixel + "x" + pixel + ".png"
   end if

;**********************************************
   if(debug) then
      wks_type="x11"
   else
      wks_type="png"
   end if

   wks = get_wks(pixel, pixel, wks_type, outFile)
   gsn_define_colormap(wks,"gui_default")

    res = get_base_res(False)
   sres = get_base_res(debug)

   sres@gsnDraw  = False
   sres@gsnFrame = False
   map = gsn_csm_map(wks, sres)
   draw(map)

   set_vc_res( res, brbsize, fg_size, 9)
   set_vc_res(sres, brbsize, bg_size, 0)

   stxres = get_text_res(tmpsize, fg_size, 16)
    txres = get_text_res(tmpsize, bg_size, 0)

   dxhlf = 0.5*(res@vpWidthF - 2.0*res@vpXF)/nlon
   dyhlf = 0.5*(res@vpHeightF - 2.0*(1.0-res@vpYF))/(nlat-1)

  ;Define NDC positions
   x = fspan(res@vpXF + dxhlf, res@vpWidthF - res@vpXF - dxhlf, nlon)
   y = fspan((1.0 - res@vpYF) + dyhlf, res@vpHeightF - (1.0 - res@vpYF) - dyhlf, nlat)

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
   plot2=gsn_csm_vector_map(wks, uu_grd, vv_grd, sres) 
   plot1=gsn_csm_vector_map(wks, uu_grd, vv_grd,  res) 
   draw(wks)

   lat_tmp = lon_grd
   do k = 0, nlat - 1
      lat_tmp = lat_grd(k)
      labels = sprintf("%2.0f", tt_grd(k, :))
    
      gsn_text(wks, plot1, labels, lon_grd, lat_tmp,  txres)
      gsn_text(wks, plot1, labels, lon_grd, lat_tmp, stxres)
   end do

   frame(wks)     ; advance the frame

   delete(wks)

   if((zoomLevel .gt. 0) .and. (.not. debug)) then
      system("$NGWX_HOME/tod/slice_domain.sh " + outDir + " " + outFile + " " + zoomLevel + " &")
   end if
end  

