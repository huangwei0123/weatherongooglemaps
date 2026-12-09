;Utility programs

undef("split_point")
function split_point(xlon:float)
local n, nlon
begin
   nlon = dimsizes(xlon)
   np = -1
   do n = 0, nlon - 2
      if((xlon(n) .le. 180.0) .and. (xlon(n + 1) .gt. 180.0)) then
         np = n
         break
      end if
      if((xlon(n) .ge. 180.0) .and. (xlon(n + 1) .lt. 180.0)) then
         np = n
         break
      end if
   end do

  ;print("np = " + np)

   return np
end

undef("split_latlon")
function split_latlon(xlat:float, xlon:float, np:integer)
local clat, nlon
begin
   nlon = dimsizes(xlon)

   clat = xlat(np) + (180.0 - xlon(np)) \
        * (xlat(np + 1) - xlat(np)) / (xlon(np + 1) - xlon(np))

   wlat = xlat(0:np)
   wlon = xlon(0:np)

   wlat(np) = clat
   if(wlon(0) .gt. 180.) then
      wlon(np) = 180.0 + 0.001
   else
      wlon(np) = 180.0 - 0.001
   end if
  
   elat = xlat(np:nlon-1)
   elon = xlon(np:nlon-1)

   elat(0) = clat
   if(elon(1) .gt. 180.) then
      elon(0) = 180.0 + 0.001
   else
      elon(0) = 180.0 - 0.001
   end if

  ;print("wlat = " + wlat + ", wlon = " + wlon)
  ;print("elat = " + elat + ", elon = " + elon)

   return ([/wlat, wlon, elat, elon/])
end

undef("split_west_line")
function split_west_line(lat[*]:float, lon[*]:float)
local clat, nlon, xlat, xlon
begin
   nlon = dimsizes(lon)

   wlat = new((/nlon + 2/), float)
   wlon = new((/nlon + 2/), float)
   elat = new((/nlon + 2/), float)
   elon = new((/nlon + 2/), float)

   uniqlist = get_unique_points(lon, lat)

   nlon = uniqlist[0]
   xlon = uniqlist[1]
   xlat = uniqlist[2]

  ;print("in split_west_line, after get_unique_points")
  ;print("xlon = " + xlon + ", xlat = "  + xlat)
 
   nw = 0
   ne = 0
   nstart = 1

   if(xlon(0) .lt. -180.0) then
      wlat(nw) = xlat(0)
      wlon(nw) = xlon(0)
     ;increase eastward, nw just follows n till hit -180.
      do n = nstart, nlon - 1
         nstart = n
         nw = n
         wlat(nw) = xlat(n)
         wlon(nw) = xlon(n)
         if(xlon(n) .ge. -180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            wlat(nw) = clat
            wlon(nw) = -180.001
            elat(ne) = clat
            elon(ne) = -179.999
            break
         end if
      end do

     ;Now the points are in east of -180.0
      do n = nstart, nlon - 1
         ne = ne + 1
         elat(ne) = xlat(n)
         elon(ne) = xlon(n)
      end do
   else
     ;decrease eastward, ne just follows n till hit -180.
      elat(ne) = xlat(0)
      elon(ne) = xlon(0)
      do n = nstart, nlon - 1
         nstart = n
         ne = n
         elat(ne) = xlat(n)
         elon(ne) = xlon(n)
         if(xlon(n) .lt. -180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            wlat(nw) = clat
            wlon(nw) = -180.001
            elat(ne) = clat
            elon(ne) = -179.999
            break
         end if
      end do

     ;Now the points are in west of -180.0
      do n = nstart, nlon - 1
         nw = nw + 1
         wlat(nw) = xlat(n)
         wlon(nw) = xlon(n)
      end do
   end if

   ret_wlat = wlat(0:nw)
   ret_wlon = wlon(0:nw) + 360.0

   ret_elat = elat(0:ne)
   ret_elon = elon(0:ne)

   delete([/n, nw, ne, wlat, wlon, elat, elon, xlat, xlon/])

   return ([/ret_wlat, ret_wlon, ret_elat, ret_elon/])
end

undef("split_east_line")
function split_east_line(lat[*]:float, lon[*]:float)
local clat, nlon, xlat, xlon
begin
   nlon = dimsizes(lon)

   wlat = new((/nlon + 2/), float)
   wlon = new((/nlon + 2/), float)
   elat = new((/nlon + 2/), float)
   elon = new((/nlon + 2/), float)

   uniqlist = get_unique_points(lon, lat)

   nlon = uniqlist[0]
   xlon = uniqlist[1]
   xlat = uniqlist[2]
 
   nw = 0
   ne = 0
   nstart = 1

   if(xlon(0) .lt. 180.0) then
      wlat(nw) = xlat(0)
      wlon(nw) = xlon(0)
     ;increase eastward, nw just follows n till hit 180.
      do n = nstart, nlon - 1
         nstart = n
         nw = n
         wlat(nw) = xlat(n)
         wlon(nw) = xlon(n)
         if(xlon(n) .ge. 180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            wlat(nw) = clat
            wlon(nw) = 179.999
            elat(ne) = clat
            elon(ne) = 180.001
            break
         end if
      end do

     ;Now the points are in east of 180.0
      do n = nstart, nlon - 1
         ne = ne + 1
         elat(ne) = xlat(n)
         elon(ne) = xlon(n)
      end do
   else
     ;decrease eastward, ne just follows n till hit 180.
      elat(ne) = xlat(0)
      elon(ne) = xlon(0)
      do n = nstart, nlon - 1
         nstart = n
         ne = n
         elat(ne) = xlat(n)
         elon(ne) = xlon(n)
         if(xlon(n) .lt. 180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            wlat(nw) = clat
            wlon(nw) = 179.999
            elat(ne) = clat
            elon(ne) = 180.001
            break
         end if
      end do

     ;Now the points are in west of 180.0
      do n = nstart, nlon - 1
         nw = nw + 1
         wlat(nw) = xlat(n)
         wlon(nw) = xlon(n)
      end do
   end if

   ret_wlat = wlat(0:nw)
   ret_wlon = wlon(0:nw)

   ret_elat = elat(0:ne)
   ret_elon = elon(0:ne) - 360.0

   delete([/n, nw, ne, wlat, wlon, elat, elon, xlat, xlon/])

   return ([/ret_wlat, ret_wlon, ret_elat, ret_elon/])
end

undef("split_east_circle")
function split_east_circle(lat:float, lon:float)
local clat, nlon
begin
   nlon = dimsizes(lon)

   wlat = new((/nlon + 2/), float)
   wlon = new((/nlon + 2/), float)
   elat = new((/nlon + 2/), float)
   elon = new((/nlon + 2/), float)

   uniqlist = get_unique_points(lon, lat)

   nlon = uniqlist[0]
   xlon = uniqlist[1]
   xlat = uniqlist[2]
 
   nw = 0
   ne = 0
   nstart = 1

   if(xlon(0) .lt. 180.0) then
      wlat(nw) = xlat(0)
      wlon(nw) = xlon(0)
     ;increase eastward, nw just follows n till hit 180.
      do n = nstart, nlon - 1
         nstart = n
         nw = n
         wlat(nw) = xlat(n)
         wlon(nw) = xlon(n)
         if(xlon(n) .ge. 180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            wlat(nw) = clat
            wlon(nw) = 179.999
            elat(ne) = clat
            elon(ne) = 180.001
            break
         end if
      end do

     ;Now the points are in east of 180.0
      do n = nstart, nlon - 1
         nstart = n
         ne = ne + 1
         elat(ne) = xlat(n)
         elon(ne) = xlon(n)
         if(xlon(n) .lt. 180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            nw = nw + 1
            wlat(nw) = clat
            wlon(nw) = 179.999
            elat(ne) = clat
            elon(ne) = 180.001
            nstart = n
            break
         end if
      end do

     ;The the rest should be in west
      do n = nstart, nlon - 1
         nw = nw + 1
         wlat(nw) = xlat(n)
         wlon(nw) = xlon(n)
      end do

      n = nlon - 1
      if(xlon(n) .ge. 180.0) then
         clat = 0.5*(xlat(n) + xlat(0))
         nw = nw + 1
         ne = ne + 1
         wlat(nw) = clat
         wlon(nw) = 179.999
         elat(ne) = clat
         elon(ne) = 180.001
      end if
   else
     ;decrease eastward, ne just follows n till hit 180.
      elat(ne) = xlat(0)
      elon(ne) = xlon(0)
      do n = nstart, nlon - 1
         nstart = n
         ne = n
         elat(ne) = xlat(n)
         elon(ne) = xlon(n)
         if(xlon(n) .lt. 180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            wlat(nw) = clat
            wlon(nw) = 179.999
            elat(ne) = clat
            elon(ne) = 180.001
            break
         end if
      end do

     ;Now the points are in west of 180.0
      do n = nstart, nlon - 1
         nstart = n
         nw = nw + 1
         wlat(nw) = xlat(n)
         wlon(nw) = xlon(n)
         if(xlon(n) .ge. 180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            ne = ne + 1
            elat(ne) = clat
            elon(ne) = 180.001
            wlat(nw) = clat
            wlon(nw) = 179.999
            break
         end if
      end do

     ;The the rest should be in east
      do n = nstart, nlon - 1
         ne = ne + 1
         elat(ne) = xlat(n)
         elon(ne) = xlon(n)
      end do

      n = nlon - 1
      if(xlon(n) .lt. 180.0) then
         clat = 0.5*(xlat(n) + xlat(0))
         nw = nw + 1
         ne = ne + 1
         elat(ne) = clat
         elon(ne) = 180.001
         wlat(nw) = clat
         wlon(nw) = 179.999
      end if
   end if

  ;print("nlon = " + nlon + ", nw = " + nw + ", ne = " + ne + ", nw + ne = " + (nw+ne))

   ret_wlat = wlat(0:nw)
   ret_wlon = wlon(0:nw)

   ret_elat = elat(0:ne)
   ret_elon = elon(0:ne) - 360.0

   delete([/n, nw, ne, wlat, wlon, elat, elon, xlat, xlon/])

   return ([/ret_wlat, ret_wlon, ret_elat, ret_elon/])
end

undef("split_west_circle")
function split_west_circle(lat:float, lon:float)
local clat, nlon
begin
   nlon = dimsizes(lon)

   wlat = new((/nlon + 2/), float)
   wlon = new((/nlon + 2/), float)
   elat = new((/nlon + 2/), float)
   elon = new((/nlon + 2/), float)
 
   uniqlist = get_unique_points(lon, lat)

   nlon = uniqlist[0]
   xlon = uniqlist[1]
   xlat = uniqlist[2]

   nw = 0
   ne = 0
   nstart = 1

   if(xlon(0) .lt. -180.0) then
      wlat(nw) = xlat(0)
      wlon(nw) = xlon(0)
     ;increase eastward, nw just follows n till hit -180.
      do n = nstart, nlon - 1
         nstart = n
         nw = n
         wlat(nw) = xlat(n)
         wlon(nw) = xlon(n)
         if(xlon(n) .ge. -180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            wlat(nw) = clat
            wlon(nw) = -180.001
            elat(ne) = clat
            elon(ne) = -179.999
            break
         end if
      end do

     ;Now the points are in east of -180.0
      do n = nstart, nlon - 1
         nstart = n
         ne = ne + 1
         elat(ne) = xlat(n)
         elon(ne) = xlon(n)
         if(xlon(n) .lt. -180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            nw = nw + 1
            wlat(nw) = clat
            wlon(nw) = -180.001
            elat(ne) = clat
            elon(ne) = -179.999
            break
         end if
      end do

     ;The the rest should be in west
      do n = nstart, nlon - 1
         nw = nw + 1
         wlat(nw) = xlat(n)
         wlon(nw) = xlon(n)
      end do

      n = nlon - 1
      if(xlon(n) .ge. -180.0) then
         clat = 0.5*(xlat(n) + xlat(0))
         nw = nw + 1
         ne = ne + 1
         wlat(nw) = clat
         wlon(nw) = -180.001
         elat(ne) = clat
         elon(ne) = -179.999
      end if
   else
     ;decrease eastward, ne just follows n till hit -180.
      elat(ne) = xlat(0)
      elon(ne) = xlon(0)
      do n = nstart, nlon - 1
         nstart = n
         ne = n
         elat(ne) = xlat(n)
         elon(ne) = xlon(n)
         if(xlon(n) .lt. -180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            wlat(nw) = clat
            wlon(nw) = -180.001
            elat(ne) = clat
            elon(ne) = -179.999
            break
         end if
      end do

     ;Now the points are in west of -180.0
      do n = nstart, nlon - 1
         nstart = n
         nw = nw + 1
         wlat(nw) = xlat(n)
         wlon(nw) = xlon(n)
         if(xlon(n) .ge. -180.0) then
            clat = 0.5*(xlat(n) + xlat(n-1))
            ne = ne + 1
            elat(ne) = clat
            elon(ne) = -179.999
            wlat(nw) = clat
            wlon(nw) = -180.001
            break
         end if
      end do

     ;The the rest should be in east
      do n = nstart, nlon - 1
         ne = ne + 1
         elat(ne) = xlat(n)
         elon(ne) = xlon(n)
      end do

      n = nlon - 1
      if(xlon(n) .lt. -180.0) then
         clat = 0.5*(xlat(n) + xlat(0))
         nw = nw + 1
         ne = ne + 1
         wlat(nw) = clat
         wlon(nw) = -180.001
         elat(ne) = clat
         elon(ne) = -179.999
      end if
   end if

  ;print("nlon = " + nlon + ", nw = " + nw + ", ne = " + ne + ", nw + ne = " + (nw+ne))

   ret_wlat = wlat(0:nw)
   ret_wlon = wlon(0:nw) + 360.0

   ret_elat = elat(0:ne)
   ret_elon = elon(0:ne)

   delete([/n, nw, ne, wlat, wlon, elat, elon/])

   return ([/ret_wlat, ret_wlon, ret_elat, ret_elon/])
end

;--------------------------------------------------------------
;interpolation using ftcurv.
undef("get_curve_line")
function get_curve_line(xi, yi)
local nis
begin
  nis = dimsizes(xi)
  nos = 10 * (nis - 1) + 1

  dlt = 1.0e-5

  if(abs(xi(1) - xi(0)) .lt. dlt) then
     nos = nos - 10
     xn = fspan(xi(1), xi(nis-1), nos)
     yn = ftcurv(xi(1:nis-1), yi(1:nis-1), xn)
     nos = nos + 1
     xo = new((/nos/), float)
     yo = new((/nos/), float)
     xo(1:nos-1) = xn
     yo(1:nos-1) = yn
     xo(0) = xi(0)
     yo(0) = yi(0)
     delete([/xn, yn/])
  else
     if(abs(xi(nis-1) - xi(nis-2)) .lt. dlt) then
        nos = nos - 10
        xn = fspan(xi(0), xi(nis-2), nos)
        yn = ftcurv(xi(0:nis-2), yi(0:nis-2), xn)
        nos = nos + 1
        xo = new((/nos/), float)
        yo = new((/nos/), float)
        xo(0:nos-2) = xn
        yo(0:nos-2) = yn
        xo(nos-1) = xi(nis-1)
        yo(nos-1) = yi(nis-1)
        delete([/xn, yn/])
     else
        xo = fspan(xi(0), xi(nis-1), nos)
        yo = ftcurv(xi, yi, xo)
     end if
  end if

  return [/nos, xo, yo/]
end

;--------------------------------------------------------------
;get unique points
undef("get_unique_points")
function get_unique_points(xi, yi)
local nis, xm, ym, i, j, n
begin
  dlt = 1.0e-10
  nis = dimsizes(xi)
  xm = xi
  ym = yi

 ;print("xi = " + xi + ", yi = "  + yi)

  n = 1
  do j = 1, nis - 1
     good_point = True
     do i = 0, n - 1
        if((abs(xm(i) - xi(j)) .lt. dlt) .and. \
           (abs(ym(i) - yi(j)) .lt. dlt)) then
           good_point = False
           break
        end if
     end do

     if(good_point) then
        xm(n) = xi(j)
        ym(n) = yi(j)
        n = n + 1
     end if
  end do

  nos = n
  xo = xm(0:nos-1)
  yo = ym(0:nos-1)

  delete([/nis, xm, ym, i, j, n/])

  return [/nos, xo, yo/]
end

;----------------------------------------------------------------------------------------
;This function expand the input array, and add wave like shape to each sigment.

undef("get_wavy_array")
function get_wavy_array(x[*]:float, y[*]:float, amp:float, length:float)
local pi, nis, na, nap, nps, n, dx, dy, ta, dist, ox, oy, nx, ny
begin
   pi  = 4.0 * atan(1.0)
   nis = dimsizes(x)

   dd  = 1.0e-9

   na  = 20
   nap = na + 1
   nah = na / 2

   nps = na * (nis - 1) + 1
   xp  = new(nps, float)
   yp  = new(nps, float)

   do n = 1, nis - 1
      ta = fspan(0.0, 1.0, nap)
      ramp = amp

      ox = fspan(x(n-1), x(n), nap)
      oy = fspan(y(n-1), y(n), nap)

      dist = sqrt((x(n)-x(n-1))^2 + (y(n) - y(n-1))^2 + dd)

      fac = 1.0 + toint(dist/length)
      ta  = fac * ta
      perturb = ramp * abs(sin(pi * ta))
      ang = atan2(y(n)-y(n-1), x(n)-x(n-1))

      nx = ox - perturb * sin(ang)
      ny = oy + perturb * cos(ang)

      inside := gc_inout(nx(1:nap-2), ny(1:nap-2), x, y)
      numb_inside := ind(inside)

     ;print("Seg. " + n + ": numb_inside = " + dimsizes(numb_inside) + ", ang = " + ang)

      if(dimsizes(numb_inside) .gt. nah) then
         xp(na*(n-1):na*n) = ox + perturb * sin(ang)
         yp(na*(n-1):na*n) = oy - perturb * cos(ang)
      else
         xp(na*(n-1):na*n) = nx
         yp(na*(n-1):na*n) = ny
      end if
   end do

   delete([/pi, nis, na, nap, nps, n, ta, dist, ang, ox, oy, nx, ny, perturb/])

   return ([/xp, yp/])
end

;--------------------------------------------------------------
;procedure to set view-port info to opt

undef("set_opt_vp")
procedure set_opt_vp(opt:logical, vpXF:float, vpYF:float, \
                     vpWidthF:float, vpHeightF:float)
begin
   opt@vpXF = vpXF
   opt@vpYF = vpYF
   opt@vpWidthF = vpWidthF
   opt@vpHeightF = vpHeightF
end

;--------------------------------------------------------------
;procedure to set the gsLine resource

undef("set_gsLine_opt")
procedure set_gsLine_opt(opt:logical, zoom_level:integer)
begin
   opt = True

   opt@gsLineColor          = "Green"
   opt@gsFillIndex          = 4    
  ;opt@gsFillIndex          = 17    
   opt@gsFillColor          = "Green"

   opt@gsLineDashPattern    = 0

   opt@gsLineLabelFontColor   = "White"                   ; color of label
   opt@gsLineLabelFontHeightF = 0.020

   opt@wave_amplitude         = 0.05    ; wave height
   opt@wave_length            = 0.05    ; wave length

   gsFillScaleF           = 0.75
   gsFillDotSizeF         = 0.25

   gsLineThicknessF       = 3.0
   gsFillLineThicknessF   = 3.0
   gsLineLabelFontHeightF = 0.018

   wave_amplitude         = 0.0125
   wave_length            = 0.025

   factor = 0.65^zoom_level

   opt@gsFillScaleF           = factor * gsFillScaleF
   opt@gsFillDotSizeF         = factor * gsFillDotSizeF
  ;opt@gsFillLineThicknessF   = factor * gsFillLineThicknessF
   opt@gsFillLineThicknessF   = gsFillLineThicknessF

  ;opt@gsLineThicknessF       = factor * gsLineThicknessF
   opt@gsLineThicknessF       = gsLineThicknessF
   opt@gsLineLabelFontHeightF = factor * gsLineLabelFontHeightF

   opt@wave_amplitude         = factor * wave_amplitude
   opt@wave_length            = factor * wave_length
end

;--------------------------------------------------------------
;procedure to set the gsLine resource

undef("set_txFont_opt")
procedure set_txFont_opt(opt:logical, zoom_level:integer)
begin
  ;opt@txFont           = 0
  ;http://www.ncl.ucar.edu/Document/Graphics/Resources/tx.shtml
  ;opt@txFont           = 21     ; filled, helvetica
  ;opt@txFont           = 16     ; stroked, gothic_english
   opt@txFont           = 22     ; helvtica Bold
   opt@txFontColor      = "Red"  ; font color (Red here).

   y_offset             = 0.050
   fintv                = 0.015
   txFontHeightF        = 0.075
   txFontThicknessF     = 2.0

   factor0 = 0.50^zoom_level
   factor1 = 0.65^zoom_level
   factor2 = 0.55^zoom_level

   opt@y_offset         = factor2 * y_offset
   opt@fintv            = factor1 * fintv

   opt@txFontHeightF    = factor0 * txFontHeightF
   opt@txFontThicknessF = txFontThicknessF
end

