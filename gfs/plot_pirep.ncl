;-------------------------------------------------------------------------------------------
undef("get_interp_value")
function get_interp_value(lon:float, lat:float, plat:float, plon:float, var:float)
begin
   nlat = dimsizes(lat)
   nlon = dimsizes(lon)
   nobs = dimsizes(plon)
   vint = new((/nobs/), float)

   EXT_LIB::interpolate2pirep_site(nlon, nlat, lon, lat, nobs, plat, plon, var, vint)

   return vint
end

;-----------------------------------------------------------------------------
undef("get_pirep_at_flight_level")
function get_pirep_at_flight_level(obs:integer, nl:integer)
begin
   fh_list = get_fh_list()
   nfl = dimsizes(fh_list)

   if(nl .le. 0) then
      bot = 0
      top = 100 * (fh_list(0) + fh_list(1))/2
   else
      if(nl .ge. nfl - 1) then
         bot = 100 * (fh_list(nfl-1) + fh_list(nfl-2))/2
         top = 100 * fh_list(nfl-1)
      else
         bot = 100 * (fh_list(nl) + fh_list(nl-1))/2
         top = 100 * (fh_list(nl) + fh_list(nl+1))/2
      end if
   end if

   numobs = dimsizes(obs@lat)
   nvalid = 0
   do n = 0, numobs - 1
     ;if(ismissing(obs@typ(n)) .or. ismissing(obs@int(n))) then
     ;   continue
     ;end if

      if((obs@alt(n) .lt. bot) .or. (obs@alt(n) .gt. top)) then
         continue
      end if

      nvalid = nvalid + 1
     ;print("No. " + nvalid + ": (" + obs@lat(n) + ", " + obs@lon(n) + "): ALT " + obs@alt(n) \
     ;    + ", type: " + obs@typ(n) + ", int: " + obs@int(n))
   end do

   if(nvalid .lt. 1) then
      return nvalid
   end if

   lat = obs@lat(0:nvalid-1)
   lon = obs@lon(0:nvalid-1)
   alt = obs@alt(0:nvalid-1)
   frq = obs@frq(0:nvalid-1)
   typ = obs@typ(0:nvalid-1)
   int = obs@int(0:nvalid-1)

   nvalid = 0
   do n = 0, numobs - 1
     ;if(ismissing(obs@typ(n)) .or. ismissing(obs@int(n))) then
     ;   continue
     ;end if

      if((obs@alt(n) .lt. bot) .or. (obs@alt(n) .gt. top)) then
         continue
      end if

      lat(nvalid) = obs@lat(n)
      lon(nvalid) = obs@lon(n)
      alt(nvalid) = obs@alt(n)
      frq(nvalid) = obs@frq(n)
      typ(nvalid) = obs@typ(n)
      int(nvalid) = obs@int(n)

      nvalid = nvalid + 1
   end do

   nvalid@lat = lat
   nvalid@lon = lon
   nvalid@alt = alt
   nvalid@frq = frq
   nvalid@typ = typ
   nvalid@int = int

   return nvalid
end

;-----------------------------------------------------------------------------
undef("gen_pirep_marks")
procedure gen_pirep_marks(wks, plot, lat, lon)
local gsres
begin
   gsres                    = True
   gsres@gsMarkerIndex      = 5
  ;gsres@gsMarkerIndex      = 16     ; Use filled dots for markers.

   gsres@gsMarkerSizeF      = 5.0
   gsres@gsMarkerThicknessF = 2.0
   gsres@gsMarkerColor      = "red"

 ;gsres@gsMarkerColor      = colors(i)
 ;gsres@gsMarkerThicknessF = 0.7*(i+1)
 ;gsn_polymarker(wks,map,lon_new(i,:),lat_new(i,:),gsres)

   gsn_polymarker(wks,plot,lon,lat,gsres)
end

;-----------------------------------------------------------------------------
undef("gen_pirep_text")
procedure gen_pirep_text(wks, plot, nobs)
local gsres
begin
   gsres                    = True
  ;gsres@txFontHeightF      = 20.0
   gsres@txFontHeightF      = 0.02
   gsres@txFontColor        = "Blue"
   gsres@txPerimOn          = True
   gsres@txPerimColor       = "Cyan"
   gsres@txPerimSpaceF      = 0.125

   int_index = (/"NEG", "SMTH-LGT", "LGT", "LGT-MOD", "MOD", \
                 "MOD-SEV", "SEV", "SEV-EXTM", "EXTM"/)

   nidx = dimsizes(int_index)

   do n = 0, nobs - 1
      text = "X"

      if(ismissing(nobs@int(n))) then
         text = "-"
         continue
      end if

      ints = 20
      do i = 0, nidx - 1
         if(nobs@int(n) .eq. int_index(i)) then
            text = tostring(i)
            ints = i
            break
         end if
      end do

      delt = tofloat(ints) - 8.0*nobs@fcst(n)

      print("No. " + n + ": (" + nobs@lat(n) + ", " + nobs@lon(n) + "): Int " + nobs@int(n) \
          + ", text " + text + ", type: " + nobs@typ(n) + ", frequency: " + nobs@frq(n) \
          + ", fcst: " + 8.0*nobs@fcst(n) + ", diff: " + delt)

      if(abs(delt) .lt. 1.5) then
         gsres@txFontColor = "White"
      else
         if(abs(delt) .gt. 3.5) then
            gsres@txFontColor = "Magenta"
         else
            gsres@txFontColor = "Blue"
         end if
      end if

      gsn_text(wks, plot, text, nobs@lon(n), nobs@lat(n), gsres)
   end do

  ;gsres@gsMarkerColor      = colors(i)
  ;gsres@gsMarkerThicknessF = 0.7*(i+1)
  ;gsn_polymarker(wks,map,lon_new(i,:),lat_new(i,:),gsres)

  ;gat = gsn_add_text(wks,plot,text,lon,lat,gsres)
end

;-----------------------------------------------------------------------------
undef("plot_pirep")
procedure plot_pirep(ncFile:file, opt:logical)
local pixel
begin
  ;factor = toint(2^zoomLevel)
  ;pixel = 256*factor
   pixel = 1024

   if(opt@debug) then
      wks = get_wks(pixel, pixel, "x11", "debug")
   else
      wks = get_wks(pixel, pixel, "png", "pirep")
   end if

   res = get_base_res(opt@debug)

   colors = get_gtg_colors()
   levels = get_gtg_levels()
   set_cn_fill_res(res, levels, colors)

   time = ncFile->time
   tidx = get_fcst_index(opt@fcHour, time)
   lev = ncFile->lev
   levstr = tostring(lev)

   if(tidx .lt. 0) then
      print("Time-index = " + tidx + ", which is not within the following forecast time:")
      print("Forecast time: " + time)
      print("NCL could not generate any images")
      return
   else
      print("Generate image for " + opt@productName + " at time index: " + tidx)
   end if

   nobs = get_pirep(opt@pirep_flnm)

   fp_list = get_fp_list()
   fh_list = get_fh_list()

   numlvl = dimsizes(fh_list)

   print("opt@productName: " + opt@productName)

   do nl = 0, numlvl - 1
      opt@flPressure = fp_list(nl)
      print("flight level: " + 100*fh_list(nl) + ", flPressure = " + fp_list(nl))
      nsel = get_pirep_at_flight_level(nobs, nl)

      if(nsel .lt. 1) then
         continue
      end if

      lvl = get1Dindex(levstr, opt@flPressure + "00")
      var = ncFile->$opt@productName$(tidx, lvl, :, :)

      vfcst := get_interp_value(var&lon, var&lat, nsel@lat, nsel@lon, var)

     ;print(vfcst)

      nsel@fcst := vfcst

      res@gsnAddCyclic = True
      res@gsnFrame     = False            ; Don't advance the frame

      res@mpMinLatF    = 20.
      res@mpMaxLatF    = 70.
      res@mpMinLonF    = -160.0
      res@mpMaxLonF    = -40.0

      plot = gsn_csm_contour_map(wks, var, res)

     ;print(nsel)

      if(nsel .gt. 0) then
        ;fpl = get_flight_pressure(fh:int)

        ;gen_pirep_marks(wks, plot, nsel@lat, nsel@lon)
         gen_pirep_text(wks, plot, nsel)
      end if

      frame(wks)
   end do
end

