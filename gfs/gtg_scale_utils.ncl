;-----------------------------------------------------------------------------------------
undef("get_fp_list")
function get_fp_list()
begin
   pressure_list  = (/1000, 850, 700, 600, 500, 400, 300, 250, 200, 150, 100/)
  ;height_list    = (/   0,  40, 100, 140, 180, 240, 300, 340, 390, 450, 530/)
   return pressure_list
end

;-----------------------------------------------------------------------------------------
undef("get_fh_list")
function get_fh_list()
begin
  ;pressure_list  = (/1000, 850, 700, 600, 500, 400, 300, 250, 200, 150, 100/)
   height_list    = (/   0,  40, 100, 140, 180, 240, 300, 340, 390, 450, 530/)
   return height_list
end

;--------------------------------------------------------------------
undef("get_var_at_flight_level")
function get_var_at_flight_level(var, pstr, lat, lon)
local lat, lon, plev, pstr, flp, cstr, idx, u
begin
   flp = 100 * get_fp_list()

   nlev = dimsizes(flp)
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)

   fl_var = new((/nlev, nlat, nlon/), float)

   do n = 0, nlev - 1
      cstr = tostring(flp(n))
      idx = get1Dindex(pstr, cstr)
     ;print("flp = " + flp + ", cstr = " + cstr + ", idx = " + idx)
      fl_var(n, :, :) = var(idx, :, :)
   end do

   fl_var!0="lev"
   fl_var!1="lat"
   fl_var!2="lon"
   fl_var&lev = flp
   fl_var&lat = lat
   fl_var&lon = lon

   return fl_var
end

;--------------------------------------------------------------------
;DTF
undef("get_scaled_dtf")
function get_scaled_dtf(dtf:float, lon:float, lat:float, plev:float)
local pstr, dtf_vals, fac, scl
begin
   pstr = tostring(toint(plev))

  ;printMinMax(dtf, True)
  ;print("min(dtf) = " + min(dtf) + ", max(dtf) = " + max(dtf))

   dtf_vals = (/0.5, 1.0, 2.0, 5.0, 8.3, 16.0/)
   fac = 0.875
   dtf_vals = fac * dtf_vals

   scl = get_scaled_variable(dtf_vals, lon, lat, plev, dtf)
   scld_dtf = get_var_at_flight_level(scl, pstr, lat, lon)

   delete([/pstr, dtf_vals, fac, scl/])

   return scld_dtf
end

;--------------------------------------------------------------------
;Frontogenesis
undef("get_scaled_fgf")
function get_scaled_fgf(fgf:float, lon:float, lat:float, lev:float)
local fgf_vals, fac, scl
begin
   pstr = tostring(toint(lev))

   fgf_vals = (/1.0e-5, 4.5e-5, 1.0e-4, 3.0e-4, 7.1e-4, 1.0e-3/)
   fac = 0.0625e-6
   fgf_vals = fac*fgf_vals

   scl = get_scaled_variable(fgf_vals, lon, lat, lev, fgf)
   scld_fgf = get_var_at_flight_level(scl, pstr, lat, lon)

   delete([/scl, fac, fgf_vals/])

   return scld_fgf
end

;--------------------------------------------------------------------
;Brown Index
undef("get_scaled_bi")
function get_scaled_bi(bi:float, lon:float, lat:float, plev:float)
local bi_vals, fac
begin
   pstr = tostring(toint(plev))

  ;print("min(bi) = " + min(bi) + ", max(bi) = " + max(bi))

   bi_vals = (/0.0, 0.01, 0.05, 0.1, 0.2, 0.4/)
   fac = 0.75
   bi_vals = fac * bi_vals

   scl = get_scaled_variable(bi_vals, lon, lat, plev, bi)
   scld_bi = get_var_at_flight_level(scl, pstr, lat, lon)

   delete([/scl, bi_vals, fac/])

   return scld_bi
end

;--------------------------------------------------------------------
;Ellrod Index
undef("get_scaled_ei")
function get_scaled_ei(ei:float, lon:float, lat:float, plev:float)
local ei_vals, fac, scl
begin
   pstr = tostring(toint(plev))

  ;print("min(ei) = " + min(ei) + ", max(ei) = " + max(ei))

   ei_vals = (/1.0e-6, 1.0e-5, 5.0e-5, 1.0e-4, 4.0e-4, 8.0e-4/)
   fac = 1.05
   ei_vals = fac * ei_vals

   scl = get_scaled_variable(ei_vals, lon, lat, plev, ei)
   scld_ei = get_var_at_flight_level(scl, pstr, lat, lon)
   delete([/scl, pstr, fac, ei_vals/])

   return scld_ei
end

;--------------------------------------------------------------------
;Richardson Number
undef("get_scaled_RichardsonNumber")
function get_scaled_RichardsonNumber(ri:float, lon:float, lat:float, plev:float)
local ri_vals, fac, scl
begin
   pstr = tostring(toint(plev))

  ;print("min(ri) = " + min(ri) + ", max(ri) = " + max(ri))

  ;Richardson Number scales
  ;ri_vals = (/-200.0, -100.0, -50.0, -10.0, 50.0, 500.0/)
   ri_vals = (/-1.0e4, -1.0e3, -10.0, 10.0, 100.0, 1.0e4/)
   fac = 0.6125
   ri_vals = fac * ri_vals

   scl = get_scaled_variable(ri_vals, lon, lat, plev, ri)
   var = get_var_at_flight_level(scl, pstr, lat, lon)

   delete([/scl, fac, ri_vals/])
   return var
end

;--------------------------------------------------------------------
;North Coralina State University scheme 1
undef("get_scaled_ncsu1")
function get_scaled_ncsu1(ncsu1:float, lon:float, lat:float, plev:float)
local ncsu1_vals, fac, scl
begin
   pstr = tostring(toint(plev))

  ;print("min(ncsu1) = " + min(ncsu1) + ", max(ncsu1) = " + max(ncsu1))
   ncsu1_vals = (/0.0, 1.0e-10, 1.0e-9, 1.0e-8, 1.0e-7, 1.0e-6/)
   fac = 1.050
   ncsu1_vals = fac * ncsu1_vals

   scl = get_scaled_variable(ncsu1_vals, lon, lat, plev, ncsu1)
   scld_ncsu1 = get_var_at_flight_level(scl, pstr, lat, lon)

   delete([/fac, scl, ncsu1_vals/])

   return scld_ncsu1
end

;--------------------------------------------------------------------
;Un-Balanced Flow
undef("get_scaled_ubf")
function get_scaled_ubf(ubf:float, lon:float, lat:float, plev:float)
local ubf_vals, fac, scl
begin
   pstr = tostring(toint(plev))

  ;print("del_h min = " + min(del_h) + ", del_h max = " + max(del_h))
  ;print("jacobian min = " + min(jacobian) + ", jacobian max = " + max(jacobian))
  ;print("c_t min = " + min(c_t) + ", c_t max = " + max(c_t))
  ;print("ubf min = " + min(ubf) + ", ubf max = " + max(ubf))

  ;ubf_max = 1.0e-9
  ;ubf = where(ubf .gt. ubf_max, ubf_max, ubf)

  ;ubf_vals = (/1.0e-9, 1.8e-9, 2.7e-9, 4.0e-9, 1.0e-8, 2.0e-8/)
   ubf_vals = (/1.0e-10, 5.0e-10, 1.0e-9, 5.0e-9, 1.0e-8, 5.0e-8/)
   fac = 1.0125
   ubf_vals = fac * ubf_vals

   scl = get_scaled_variable(ubf_vals, lon, lat, plev, ubf)
   scld_ubf = get_var_at_flight_level(scl, pstr, lat, lon)

   delete([/scl, fac, ubf_vals/])

   return scld_ubf
end

;--------------------------------------------------------------------
;Clarks' Clear Air Turbulence
undef("get_scaled_ccat")
function get_scaled_ccat(ccat:float, lon:float, lat:float, plev:float)
local ccat_vals, fac, scl
begin
   pstr = tostring(toint(plev))

  ;print("min(ccat) = " + min(ccat) + ", max(ccat) = " + max(ccat))

   ccat_vals = (/0.0, 1.0e-10, 2.0e-10, 4.0e-9, 8.0e-9, 1.6e-8/)
   fac = 0.75
   ccat_vals = fac * ccat_vals

   scl = get_scaled_variable(ccat_vals, lon, lat, plev, ccat)
   scld_ccat = get_var_at_flight_level(scl, pstr, lat, lon)

   delete([/scl, fac, ccat_vals/])

   return scld_ccat
end

;--------------------------------------------------------------------
;Eddy Dissiation Rate
undef("get_scaled_HSF4wd")
function get_scaled_HSF4wd(s_f:float, lon:float, lat:float, plev:float)
local s_f_vals, fac
begin
   s_f_vals = (/0.01, 0.05, 0.1, 0.2, 0.8, 1.6/)
   fac = 1.0020
   s_f_vals = fac * s_f_vals

   scl = get_scaled_variable(s_f_vals, lon, lat, plev, s_f)

   delete([/fac, s_f_vals/])

   return scl
end

undef("get_scaled_HSF4rh")
function get_scaled_HSF4rh(s_f:float, lon:float, lat:float, flp:float)
local s_f_vals, fac
begin
  ;print("min(s_f) = " + min(s_f) + ", max(s_f) = " + max(s_f))

   s_f_vals = (/0.001, 0.20, 0.40, 0.60, 0.80, 1.0/)
   fac = 1.125
   s_f_vals = fac * s_f_vals

   scl = get_scaled_variable(s_f_vals, lon, lat, flp, s_f)

   delete([/fac, s_f_vals/])

   return scl
end

;--------------------------------------------------------------------
undef("get_scaled_VSF4wd")
function get_scaled_VSF4wd(s_f:float, lon:float, lat:float, plev:float)
local s_f_vals, fac
begin
  ;print("min(s_f) = " + min(s_f) + ", max(s_f) = " + max(s_f))

   s_f_vals = (/0.001, 0.02, 0.1, 0.2, 0.4, 0.8/)
  ;fac = 10.0
  ;fac = 8.75
   fac = 7.5
   s_f_vals = fac * s_f_vals

   scl = get_scaled_variable(s_f_vals, lon, lat, plev, s_f)

   delete([/fac, s_f_vals/])

   return scl
end

undef("get_scaled_VSF4rh")
function get_scaled_VSF4rh(s_f:float, lon:float, lat:float, flp:float)
local s_f_vals, fac
begin
  ;print("min(s_f) = " + min(s_f) + ", max(s_f) = " + max(s_f))

   s_f_vals = (/0.001, 0.3, 0.4, 0.5, 0.65, 0.8/)
   fac = 1.0
   s_f_vals = fac * s_f_vals

   scl = get_scaled_variable(s_f_vals, lon, lat, flp, s_f)

   delete([/fac, s_f_vals/])

   return scl
end

