;-------------------------------------------------------------------------------------------
; Dll(s) = a1*s^(2/3.) + b1*s^2 - c1*s*lns
;-------------------------------------------------------------------------------------------
undef("get_Dll")
function get_Dll(s:float)
begin
   a1 = 0.0036	;Unit (m^(4/3)/s^2
   b1 = 2.4e-9  ;Unit 1/s^2
   c1 = 0.16e-9 ;Unit 1/s^2

   Dll = a1*s^(2./3) + b1*s^2 - c1*s^2*log(s)
   return Dll
end

;-------------------------------------------------------------------------------------------
; Dnn(s) = a2*s^(2/3.) + b2*s^2 - c2*s*lns
;-------------------------------------------------------------------------------------------
undef("get_Dnn")
function get_Dnn(s:float)
begin
   a2 = 0.0040  ;Unit (m^(4/3)/s^2
   b2 = 6.50e-9  ;Unit 1/s^2
   c2 = 0.43e-9 ;Unit 1/s^2

   Dnn = a2*s^(2./3) + b2*s^2 - c2*s^2*log(s)
   return Dnn
end

;-------------------------------------------------------------------------------------------
undef("get_scaled_variable")
function get_scaled_variable(scl_vals, lon, lat, lev, var)
begin
  ;scales = get_scales()
   scales = (/0.0, 0.25, 0.50, 0.75, 1.0, 1.125/)

   nval = dimsizes(scales)
   ndims = dimsizes(var)
   nlev = ndims(0)
   nlat = ndims(1)
   nlon = ndims(2)

   scl = new(ndims, float)

   EXT_LIB::calculate_scaled_index(nval, scales, scl_vals, \
                                   nlon, nlat, nlev, var, scl)

  ;scl!0="lev"
  ;scl!1="lat"
  ;scl!2="lon"
  ;scl&lev = lev
  ;scl&lat = lat
  ;scl&lon = lon
   scl@_FillValue = -1.0e20

   return scl
end

;-------------------------------------------------------------------------------------------
undef("get_2d_scaled_variable")
function get_2d_scaled_variable(scl_vals:float, var:float)
begin
  ;scales = get_scales()
   scales = (/0.0, 0.25, 0.50, 0.75, 1.0, 1.125/)

   nval = dimsizes(scales)
   ndims = dimsizes(var)
   nlat = ndims(0)
   nlon = ndims(1)

   scl = new(ndims, float)

   EXT_LIB::get_2d_scaled_index(nval, scales, scl_vals, \
                                nlon, nlat, var, scl)

   copy_VarCoords(var, scl)
   scl@_FillValue = -1.0e20

   return scl
end

;-------------------------------------------------------------------------------------------
undef("get_scaled_plot_var")
function get_scaled_plot_var(var:float, productName:string)
begin
   if("EDR" .eq. productName) then
      edr_vals = (/0.001, 0.20, 0.40, 0.60, 0.80, 1.0/)
      fac = 1.2
      edr_vals = fac * edr_vals
      plot_var = get_2d_scaled_variable(edr_vals, var)
      return plot_var
   end if

   if("SIGW" .eq. productName) then
      sigw_vals = (/0.1, 2.0, 3.0, 4.0, 5.0, 6.0/)
      fac = 1.0
      sigw_vals = fac * sigw_vals
      plot_var = get_2d_scaled_variable(sigw_vals, var)
      return plot_var
   end if

   if("DTF" .eq. productName) then
      dtf_vals = (/-20,  0.0, 10.0, 20.0, 30.0, 40.0/)
      fac = 1.0
      dtf_vals = fac * dtf_vals
      plot_var = get_2d_scaled_variable(dtf_vals, var)
      return plot_var
   end if

   if("CCAT" .eq. productName) then
      ccat_vals = (/-1.0e-7, 1.0e-9, 1.0e-8, 2.0e-8, 4.0e-8, 8.0e-8/)
      fac = 1.0
      ccat_vals = fac * ccat_vals
      plot_var = get_2d_scaled_variable(ccat_vals, var)
      return plot_var
   end if

   if("EllrodIndex" .eq. productName) then
     ;ei_vals = (/1.0e-6, 1.0e-5, 5.0e-5, 1.0e-4, 4.0e-4, 8.0e-4/)
      ei_vals = (/1.0e-6, 1.0e-5, 4.0e-5, 2.0e-4, 4.0e-4, 1.0e-3/)
      fac = 1.0
      ei_vals = fac * ei_vals
     ;printVarSummary(var)
     ;printMinMax(var, True)
      plot_var = get_2d_scaled_variable(ei_vals, var)
     ;printVarSummary(plot_var)
     ;printMinMax(plot_var, True)
      return plot_var
   end if

   if("NCSU1" .eq. productName) then
     ;ncsu1_vals = (/0.0, 1.0e-10, 1.0e-9, 1.0e-8, 1.0e-7, 1.0e-6/)
      ncsu1_vals = (/0.0, 1.0e-10, 2.0e-10, 4.0e-10, 8.0e-10, 1.6e-9/)
      fac = 1.0
      ncsu1_vals = fac * ncsu1_vals
      plot_var = get_2d_scaled_variable(ncsu1_vals, var)
      return plot_var
   end if

   if("UBF" .eq. productName) then
     ;ubf_vals = (/1.0e-10, 5.0e-10, 1.0e-9, 5.0e-9, 1.0e-8, 5.0e-8/)
      ubf_vals = (/1.0e-10, 8.0e-10, 4.0e-9, 2.0e-8, 8.0e-8, 1.6e-7/)
      fac = 1.0
      ubf_vals = fac * ubf_vals
      plot_var = get_2d_scaled_variable(ubf_vals, var)
      return plot_var
   end if

   if("Frontogenesis" .eq. productName) then
     ;fgf_vals = (/1.0e-11, 4.5e-11, 1.0e-10, 3.0e-10, 7.1e-10, 1.0e-9/)
     ;fac = 0.375
      fgf_vals = (/1.0e-11, 1.0e-10, 4.0e-9, 1.0e-8, 8.0e-8, 8.0e-7/)
      fac = 1.0
      fgf_vals = fac * fgf_vals
      plot_var = get_2d_scaled_variable(fgf_vals, var)
      return plot_var
   end if

   if("BrownIndex" .eq. productName) then
     ;bi_vals = (/0.0, 0.01, 0.05, 0.1, 0.2, 0.4/)
     ;fac = 100.0
      bi_vals = (/0.0, 10.0, 100.0, 200.0, 300.0, 400.0/)
      fac = 1.0
      bi_vals = fac * bi_vals
      plot_var = get_2d_scaled_variable(bi_vals, var)
      return plot_var
   end if

   if("RichardsonNumber" .eq. productName) then
     ;ri_vals = (/-200.0, -20.0, -2.0, -0.6, -0.3, 0.5/)
      ri_vals = (/-20.0, -10.0, -2.0, -0.8, -0.4, 0.5/)
      fac = 1.0
      ri_vals = fac * ri_vals
      printVarSummary(var)
      printMinMax(var, True)
      plot_var = get_2d_scaled_variable(ri_vals, var)
      printVarSummary(plot_var)
      printMinMax(plot_var, True)
      return plot_var
   end if

   return var
end

;---------------------------------------------------------------------------------------------------
undef("get_uv_pressure_shear")
function get_uv_pressure_shear(f:file)
begin
   lat_0 = f->lat_0
   lon_0 = f->lon_0
   lev = f->lv_ISBL0

   uu = f->UGRD_P0_L100_GLL0
   vv = f->VGRD_P0_L100_GLL0

   u = lonFlip(uu(:,::-1,:))
   v = lonFlip(vv(:,::-1,:))

   lat = lat_0(::-1)
   lon = lonFlip(lon_0)
   lon = where(lon .ge.180.0, lon - 360.0, lon)

   nlev = dimsizes(lev)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)

   ups = new((/nlev,nlat,nlon/), float)
   vps = new((/nlev,nlat,nlon/), float)
   prs = tofloat(lev)

   EXT_LIB::calculate_pressure_shear(nlon, nlat, nlev, u, v, prs, ups, vps)

   lst = [/ups, vps/]

   delete([/uu, vv, u, v, lat, lon, lat_0, lon_0, lev, prs/])

   return lst
end

;---------------------------------------------------------------------------------------------------
; Frontogenesis function: 
; Bluestein 1993, p. 253. Observations and Theory of Weather System. Vol. II
; Synoptic-Dynamic Meteorology in Midlatitudes. Oxford University Press. 594pp.
; Unit: m^2/(s^2 K^2)
;
;    on isentropical level
;
;    Ftheta = [(p u /p theta) * D((p u /p theta))/Dt
;           +  (p v /p theta) * D((p v /p theta))/Dt] / abs(p wspd / p theta)
;
;    on pressure level
;
;    Fpressure = [(p u /p prs) * D((p u /p prs))/Dt
;              +  (p v /p prs) * D((p v /p prs))/Dt]
;
;---------------------------------------------------------------------------------------------------
undef("get_Original_FrontogenesisFunction")
function get_Original_FrontogenesisFunction(f:file)
begin
   flnm = getfilepath(f)
  ;print("flnm: " + flnm)

   flnm_chararray = tochar(flnm)

   nchars = dimsizes(flnm_chararray)

  ;print("nchars = " + nchars)

   fcHour = toint(tostring(flnm_chararray(nchars-3:nchars-1)))

  ;print("flnm_chararray: " + flnm_chararray)
  ;print("fcHour: " + fcHour)

   prev_flnm = flnm_chararray(:nchars-4) + sprinti("%3.3d", fcHour - 6)
   fcst_flnm = flnm_chararray(:nchars-4) + sprinti("%3.3d", fcHour + 6)

   if(fcHour .ge. 72) then
      f_prev = addfile(prev_flnm, "r")
      f_fcst = addfile(flnm, "r")
      dt = 6.0*3600.0
   else
      if(fcHour .le. 0) then
         f_prev = addfile(flnm, "r")
         f_fcst = addfile(fcst_flnm, "r")
         dt = 6.0*3600.0
      else
         f_prev = addfile(prev_flnm, "r")
         f_fcst = addfile(fcst_flnm, "r")
         dt = 12.0*3600.0
      end if
   end if

   uvoplist_past = get_uv_pressure_shear(f_prev)
   uvoplist_curr = get_uv_pressure_shear(f)
   uvoplist_fcst = get_uv_pressure_shear(f_fcst)

   uop_past = uvoplist_past[0]
   vop_past = uvoplist_past[1]

   uop_curr = uvoplist_curr[0]
   vop_curr = uvoplist_curr[1]

   uop_fcst = uvoplist_fcst[0]
   vop_fcst = uvoplist_fcst[1]

   uop = 0.25*(uop_past + 2.0*uop_curr + uop_fcst)
   vop = 0.25*(vop_past + 2.0*vop_curr + vop_fcst)

   duop = (uop_fcst - uop_past)/dt
   dvop = (vop_fcst - vop_past)/dt

   fgf = uop * duop + vop * dvop

   delete([/uop_past, vop_past, uop_curr, vop_curr, uop_fcst, vop_fcst, \
            uop, vop, duop, dvop, prev_flnm, fcst_flnm, f_prev, f_fcst, dt, \
            uvoplist_past, uvoplist_curr, uvoplist_fcst/])

   return fgf
end

;---------------------------------------------------------------------------------------------------
undef("get_FrontogenesisFunction")
function get_FrontogenesisFunction(f:file)
begin
   lat_0 = f->lat_0
   lon_0 = f->lon_0
   lev   = f->lv_ISBL0

   lat = lat_0(::-1)
   lon = lonFlip(lon_0)
   lon = where(lon .ge.180.0, lon - 360.0, lon)

   fgf = get_Original_FrontogenesisFunction(f)
  ;print("min(fgf) = " + min(fgf) + ", max(fgf) = " + max(fgf))

   delete([/lat, lat_0, lon, lon_0, lev/])

   return fgf
end

