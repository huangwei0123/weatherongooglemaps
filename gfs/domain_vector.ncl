;plot wind vector and temperature on tile.
undef("domain_vector")
procedure domain_vector(zoomLevel:integer, \
                        lon:float, lat:float, \
                        uu:float, vv:float, tt:float, \
                        outFile:string, debug:logical)
begin
  ;bg_size = 7.0
  ;fg_size = 3.0
   bg_size = 5.0
   fg_size = 3.0
   resolution = 0.25d

  ;base_brbsize = 0.10
  ;base_tmpsize = 0.06
   base_brbsize = 0.10
   base_tmpsize = 0.05
   base_nlat    = 3
   base_nlon    = 3

   factor = toint(2^zoomLevel)
   nlat = base_nlat * factor
   nlon = base_nlon * factor
   brbsize = base_brbsize / factor
   tmpsize = base_tmpsize / factor
 
  ;print("factor=" + factor)
  ;print("nlat=" + nlat)
  ;print("nlon=" + nlon)

   pixel = 256 * factor

;---------------------------------------------------------------
   if(debug) then
      wks_type="x11"
   else
     ;wks_type="png"
      wks_type="qt"
      set_split_info(0, zoomLevel, 0, 0, 1)
   end if

   wks = get_wks(pixel, pixel, wks_type, outFile)
  ;gsn_define_colormap(wks,"gui_default")
   gsn_define_colormap(wks,"BlGrYeOrReVi200")

   fres = get_base_res(False)
   bres = get_base_res(debug)

   bres@gsnDraw  = False
   bres@gsnFrame = False
   map = gsn_csm_map(wks, bres)
   draw(map)

;---------------------------------------------------------------
   set_vc_res(fres, brbsize, fg_size, "green")
   set_vc_res(bres, brbsize, bg_size, "black")

   ftxres = get_text_res(tmpsize, fg_size, "gold")
   btxres = get_text_res(tmpsize, bg_size, "black")

   dxhlf = 0.5*(fres@vpWidthF - 2.0*fres@vpXF)/nlon
   dyhlf = 0.5*(fres@vpHeightF - 2.0*(1.0-fres@vpYF))/nlat

  ;Define NDC positions
   x = fspan(fres@vpXF + dxhlf, fres@vpWidthF - fres@vpXF - dxhlf, nlon)
   y = fspan((1.0 - fres@vpYF) + dyhlf, fres@vpHeightF - (1.0 - fres@vpYF) - dyhlf, nlat)

  ;Here we use this function to get variable defined with attributes.
  ;Its values will be assigned later
   lat_grd = latGlobeF(nlat, "lat", "latitude" , "degrees_north")  ; 89S -> 89N
   lon_grd = lonGlobeF(nlon, "lon", "longitude", "degrees_east" )  ; 1.5E->358.5E

  ;print("lon_grd before flip " + lon_grd)

   lon_grd = lonFlip(lon_grd)

  ;print("lon_grd after flip " + lon_grd)

   lon_grd = where(lon_grd .ge. 180.0, lon_grd-360.0, lon_grd)

;---------------------------------------------------------------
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

   lat_grd!0 = "lat_grd"
   lat_grd&lat_grd = lat_grd

   lon_grd!0 = "lon_grd"
   lon_grd&lon_grd = lon_grd

  ;print(lon)
  ;print(lat)
  ;print(lon_grd)
  ;print(lat_grd)

  ;Get u,v,t value at geo-coord.
   uu_grd = linint2_Wrap(lon, lat, uu, False, lon_grd, lat_grd, 1)
   vv_grd = linint2_Wrap(lon, lat, vv, False, lon_grd, lat_grd, 1)
   tt_grd = linint2_Wrap(lon, lat, tt, False, lon_grd, lat_grd, 1)
   tt_grd = tt_grd - 273.15

  ;printVarSummary(uu_grd)
  ;printVarSummary(vv_grd)
  ;printVarSummary(tt_grd)

  ;print("uu_grd(::4, ::4) = " + uu_grd(::4, ::4))
  ;print("vv_grd(::4, ::4) = " + vv_grd(::4, ::4))
  ;print("tt_grd(::4, ::4) = " + tt_grd(::4, ::4))

;---------------------------------------------------------------
   bres@gsnAddCyclic = False
   fres@gsnAddCyclic = False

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
end  

