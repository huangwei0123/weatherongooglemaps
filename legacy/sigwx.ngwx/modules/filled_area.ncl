load "$NGWX_HOME/modules/utils.ncl"

;Email form Kyle Tupin regarding fill types:

;Steve,

;Is there a list in the old Tcl code Steve of all of the area fill types?

;Tom Viner the drawing team supervisor can confirm all of the fills. I am cc to him.

;High level sig wx fill types:
;	Green (thunderstorms convective fill)

;Low Level fill types
;	Green rainshowers
;	Red (convective thunderstorms)
;	Yellow (fog)
;	White (snow/frozen)

;Don't know if there is a freezing drizzle/frozen rain fill  (Tom verify this)


;--------------------------------------------------------------
;function to get plot options for each zoom level

undef("area_options")
function area_options(zoom_level:integer)
begin
   opt = True

   numb_symbols = 90
   font_index  = new((/numb_symbols/), integer)
   font_color  = new((/numb_symbols/), string)
   fill_symbol = new((/numb_symbols/), string)
   center_symbol = new((/numb_symbols/), string)

  ;Default everything to white
   font_index  = 137
   font_color  = "white"
   fill_symbol = "R"        ; A circle
   center_symbol = "w"

  ;Snow
   font_index(34) = 137
   font_color(34) = "White"
   fill_symbol(34) = "h"
   center_symbol(34) = "h"

  ;Fog
   font_index(41) = 137
   font_color(41) = "Yellow"
   fill_symbol(41) = "i"
   center_symbol(41) = "i"

  ;Convective (thunder storm)
   font_index(42) = 136
   font_color(42) = "Red"
   fill_symbol(42) = "g"
  ;center_symbol(42) = "%"
   center_symbol(42) = "2"

  ;rainshower
   font_index(43) = 137
   font_color(43) = "Green"
   fill_symbol(43) = "g"
  ;center_symbol(43) = str_get_sq()
   center_symbol(43) = ","

   opt@font_index       = font_index
   opt@font_color       = font_color
   opt@fill_symbol      = fill_symbol
   opt@center_symbol    = center_symbol

   set_txFont_opt(opt, zoom_level)

   opt@txFont           = 137
   opt@txFontColor     := "Green"
   opt@txFontHeightF    = 0.015
   opt@txFontThicknessF = 2.0
   opt@fintv            = 0.015

   factor = 0.65^zoom_level
   opt@txFontThicknessF = 2.0
   opt@txFontHeightF    = factor * opt@txFontHeightF
   opt@fintv            = factor * opt@fintv

   return opt
end

;--------------------------------------------------------------
;Precedure to fill an area
;Refrence site:	http://ncl.ucar.edu/Document/Graphics/Resources/gs.shtml
undef("fill_area")
procedure fill_area(lon:float, lat:float, fill_numb:integer,
                    wks, plot:graphic, txres:logical, opt:logical)
local minx, maxx, miny, maxy, nx, ny, x, y, rx, ry, \
      cx, cy, inside
begin
   if(all(lon .ge. 180.0)) then
      lon = lon - 360.0
   end if

   if(all(lon .lt. -180.0)) then
      lon = lon + 360.0
   end if

   if(any(lon .gt. 180.0)) then
      latlon_list = split_east_circle(lat, lon)

      wlat = latlon_list[0]
      wlon = latlon_list[1]
      fill_area(wlon, wlat, fill_numb, wks, plot, txres, opt)

      elat = latlon_list[2]
      elon = latlon_list[3]
      fill_area(elon, elat, fill_numb, wks, plot, txres, opt)

      delete(latlon_list)
      
      return
   end if

   if(any(lon .lt. -180.0)) then
      latlon_list = split_west_circle(lat, lon)

      wlat = latlon_list[0]
      wlon = latlon_list[1]
      fill_area(wlon, wlat, fill_numb, wks, plot, txres, opt)

      elat = latlon_list[2]
      elon = latlon_list[3]
      fill_area(elon, elat, fill_numb, wks, plot, txres, opt)

      delete(latlon_list)

      return
   end if

   fintv = opt@fintv
   fill_symbol = opt@fill_symbol(fill_numb)
   center_symbol = opt@center_symbol(fill_numb)

   x = new(dimsizes(lon), float)
   y = new(dimsizes(lat), float)
   datatondc(plot, lon, lat, x, y)

  ;print("lon = " + lon + ", lat = " + lat + ", x = " + x + ", y = " + y)

   miny = min(y)
   maxy = max(y)
   minx = min(x)
   maxx = max(x)

   ny = 1 + toint((maxy - miny)/fintv)
   nx = 1 + toint((maxx - minx)/fintv)

   if(ny .lt. 2) then
      ny = 2
   end if

   if(nx .lt. 2) then
      nx = 2
   end if

   ry = new((/ny, nx/), float)
   rx = new((/ny, nx/), float)

   do j = 0, ny - 1
      do i = 0, nx - 1
         ry(j, i) = miny + j*fintv
         rx(j, i) = minx + i*fintv
      end do
   end do

   inside = gc_inout(rx, ry, x, y)
  ;inside = pointsInPolygon_2(rx, ry, x, y)

  ;print("ny = " + ny + ", nx = " + nx)
  ;print(inside(::10, ::10))

   n4 = 0
   n3 = 0
   n2 = 0
   n1 = 0
   nc = 0
   nf = 0
   cx = 0.0
   cy = 0.0

   if(any(inside)) then
      symbols = new((/ny * nx/), string)
      fyc = new((/ny * nx/), float)
      fxc = fyc

      fyf = fyc
      fxf = fxc

      fy3 = fyc
      fx3 = fxc

      fy2 = fyc
      fx2 = fxc

      fy1 = fyc
      fx1 = fxc

      do j = 0, ny - 2
      do i = 0, nx - 2
         cy = 0.25*(ry(j, i) + ry(j, i+1) \
                  + ry(j+1, i) + ry(j+1, i+1))
         cx = 0.25*(rx(j, i) + rx(j, i+1) \
                  + rx(j+1, i) + rx(j+1, i+1))

        ;low-left in
         if(inside(j, i)) then
           ;top-left in
            if(inside(j+1, i)) then
              ;low-rite in
               if(inside(j, i + 1)) then
                 ;top-rite in
                  if(inside(j+1, i + 1)) then
                     if(mod(n4, 3) .eq. 0) then
                        fyc(nc) = cy
                        fxc(nc) = cx
                        nc = nc + 1
                     else
                        fyf(nf) = cy
                        fxf(nf) = cx
                        nf = nf + 1
                     end if
                     n4 = n4 + 1
                 ;top-rite out
                  else
                     fy = (ry(j, i) + ry(j, i+1) + ry(j+1, i)) / 3.0
                     fx = (rx(j, i) + rx(j, i+1) + rx(j+1, i)) / 3.0
                     fy3(n3) = 0.5*(cy + fy)
                     fx3(n3) = 0.5*(cx + fx)
                     n3 = n3 + 1
                  end if
              ;low-rite out
               else
                 ;top-rite in
                  if(inside(j+1, i + 1)) then
                     fy = (ry(j, i) + ry(j+1, i) + ry(j+1, i+1)) / 3.0
                     fx = (rx(j, i) + rx(j+1, i) + rx(j+1, i+1)) / 3.0
                     fy3(n3) = 0.5*(cy + fy)
                     fx3(n3) = 0.5*(cx + fx)
                     n3 = n3 + 1
                 ;top-rite out
                  else
                     fy = 0.5 * (ry(j, i) + ry(j+1, i))
                     fx = 0.5 * (rx(j, i) + rx(j+1, i))
                     fy2(n2) = 0.5*(cy + fy)
                     fx2(n2) = 0.5*(cx + fx)
                     n2 = n2 + 1
                  end if
               end if
           ;top-left out
            else
              ;low-rite in
               if(inside(j, i + 1)) then
                 ;top-rite in
                  if(inside(j+1, i + 1)) then
                     fy = (ry(j, i) + ry(j, i+1) + ry(j+1, i+1)) / 3.0
                     fx = (rx(j, i) + rx(j, i+1) + rx(j+1, i+1)) / 3.0
                     fy3(n3) = 0.5*(cy + fy)
                     fx3(n3) = 0.5*(cx + fx)
                     n3 = n3 + 1
                 ;top-rite out
                  else
                     fy = 0.5 * (ry(j, i) + ry(j, i+1))
                     fx = 0.5 * (rx(j, i) + rx(j, i+1))
                     fy2(n2) = 0.5*(cy + fy)
                     fx2(n2) = 0.5*(cx + fx)
                     n2 = n2 + 1
                  end if
              ;low-rite out
               else
                 ;top-rite in
                  if(inside(j+1, i + 1)) then
                     fy = 0.5 * (ry(j+1, i) + ry(j+1, i+1))
                     fx = 0.5 * (rx(j+1, i) + rx(j+1, i+1))
                     fy2(n2) = 0.5*(cy + fy)
                     fx2(n2) = 0.5*(cx + fx)
                     n2 = n2 + 1
                 ;top-rite out
                  else
                     fy1(n1) = 0.25*(cy + 3.0*ry(j, i))
                     fx1(n1) = 0.25*(cx + 3.0*rx(j, i))
                     n1 = n1 + 1
                  end if
               end if
            end if
        ;low-left out
         else
           ;top-left in
            if(inside(j+1, i)) then
              ;low-rite in
               if(inside(j, i + 1)) then
                 ;top-rite in
                  if(inside(j+1, i + 1)) then
                     fy = (ry(j, i+1) \
                          +  ry(j+1, i) + ry(j+1, i+1)) / 3.0
                     fx = (rx(j, i+1) \
                          +  rx(j+1, i) + rx(j+1, i+1)) / 3.0
                     fy3(n3) = 0.5*(cy + fy)
                     fx3(n3) = 0.5*(cx + fx)
                     n3 = n3 + 1
                 ;top-rite out
                  else
                     fy = 0.5 * (ry(j, i+1) + ry(j+1, i))
                     fx = 0.5 * (rx(j, i+1) + rx(j+1, i))
                     fy2(n2) = 0.5*(cy + fy)
                     fx2(n2) = 0.5*(cx + fx)
                     n2 = n2 + 1
                  end if
              ;low-rite out
               else
                 ;top-rite in
                  if(inside(j+1, i + 1)) then
                     fy = 0.5 * (ry(j+1, i) + ry(j+1, i+1))
                     fx = 0.5 * (rx(j+1, i) + rx(j+1, i+1))
                     fy2(n2) = 0.5*(cy + fy)
                     fx2(n2) = 0.5*(cx + fx)
                     n2 = n2 + 1
                 ;top-rite out
                  else
                     fy1(n1) = 0.25*(cy + 3.0*ry(j+1, i))
                     fx1(n1) = 0.25*(cx + 3.0*rx(j+1, i))
                     n1 = n1 + 1
                  end if
               end if
           ;top-left out
            else
              ;low-rite in
               if(inside(j, i + 1)) then
                 ;top-rite in
                  if(inside(j+1, i + 1)) then
                     fy = 0.5 * (ry(j, i+1) + ry(j+1, i+1))
                     fx = 0.5 * (rx(j, i+1) + rx(j+1, i+1))
                     fy2(n2) = 0.5*(cy + fy)
                     fx2(n2) = 0.5*(cx + fx)
                     n2 = n2 + 1
                 ;top-rite out
                  else
                     fy1(n1) = 0.25*(cy + 3.0*ry(j, i+1))
                     fx1(n1) = 0.25*(cx + 3.0*rx(j, i+1))
                     n1 = n1 + 1
                  end if
              ;low-rite out
               else
                 ;top-rite in
                  if(inside(j+1, i + 1)) then
                     fy1(n1) = 0.25*(cy + 3.0*ry(j+1, i+1))
                     fx1(n1) = 0.25*(cx + 3.0*rx(j+1, i+1))
                     n1 = n1 + 1
                 ;top-rite out
                 ;else
                  end if
               end if
            end if
         end if
      end do
      end do

      if(nc .gt. 0) then
         txres@txFont = opt@font_index(fill_numb)
         txres@txFontColor = opt@font_color(fill_numb)
         txres@txFontHeightF = 1.05 * opt@txFontHeightF
         symbols = center_symbol
         gsn_text_ndc(wks, symbols(0:nc-1), fxc(0:nc-1), fyc(0:nc-1), txres)
      end if

      symbols = fill_symbol
      if(nf .gt. 0) then
         txres@txFont = 137
         txres@txFontColor = opt@font_color(fill_numb)
         txres@txFontHeightF = opt@txFontHeightF
         gsn_text_ndc(wks, symbols(0:nf-1), fxf(0:nf-1), fyf(0:nf-1), txres)
      end if

      if(n3 .gt. 0) then
         txres@txFont = 137
         txres@txFontColor = opt@font_color(fill_numb)
         txres@txFontHeightF = 0.75 * opt@txFontHeightF
         gsn_text_ndc(wks, symbols(0:n3-1), fx3(0:n3-1), fy3(0:n3-1), txres)
      end if

      if(n2 .gt. 0) then
         txres@txFont = 137
         txres@txFontColor = opt@font_color(fill_numb)
         txres@txFontHeightF = 0.5 * opt@txFontHeightF
         gsn_text_ndc(wks, symbols(0:n2-1), fx2(0:n2-1), fy2(0:n2-1), txres)
      end if

      if(n1 .gt. 0) then
         txres@txFont = 137
         txres@txFontColor = opt@font_color(fill_numb)
         txres@txFontHeightF = 0.25 * opt@txFontHeightF
         gsn_text_ndc(wks, symbols(0:n1-1), fx1(0:n1-1), fy1(0:n1-1), txres)
      end if

      delete([/fy1, fx1, fy2, fx2, fy3, fx3, fyc, fxc, fyf, fxf/])
   end if

   np = n1 + n2 + n3 + nc + nf
   if(np .lt. 1) then
      avgx = avg(x)
      avgy = avg(y)
      txres@txFont = opt@font_index(fill_numb)
      txres@txFontHeightF = 0.25 * opt@txFontHeightF
      gsn_text_ndc(wks, center_symbol, avgx, avgy, txres)
      txres@txFont = 137
   end if

  ;print("np = " + np)

   delete([/minx, maxx, miny, maxy, nx, ny, x, y, rx, ry, \ 
            cx, cy, inside/])
   delete([/n1, n2, n3, nc, nf/])
end

;--------------------------------------------------------------
;Precedure to plot area

undef("plot_areas")
procedure plot_areas(num_areas, area_strs, wks, plot, opt)
local begTime, endTime, n, info, data_str, latlon_str, lon, lat, \
      pareas, plines, nptns, newlon, newlat
begin
   begTime = get_cpu_time()

   if(num_areas .le. 0) then
      return
   end if

   print("num_areas = " + num_areas)

   txres                    = True                      ; text mods desired
   txres@txFont             = opt@txFont
   txres@txFontColor        = opt@txFontColor
   txres@txFontHeightF      = opt@txFontHeightF
   txres@txFontThicknessF   = opt@txFontThicknessF

   font_color               = opt@font_color
  ;print("font_color = " + font_color)

   nl = str_get_nl()

   do n = 0, num_areas - 1
     ;print(nl + nl + nl + "area: " + n)
     ;print("area_strs " + n + ": <" + area_strs(n) + ">")

      info := str_split(area_strs(n), "{")
     ;print("info = <" + info + ">")

      data_str := str_split(info(1), "}")
     ;print("data_str = " + data_str)

      latlon_str := str_split(data_str(0), " ")
      lon := tofloat(latlon_str(0::2))
      lat := tofloat(latlon_str(1::2))

      fill_type = str_get_field(data_str(1), 2, " ")
      fill_numb = toint(str_get_field(fill_type, 2, "_"))

      txres@txFontThicknessF   = opt@txFontThicknessF
      if((fill_numb .ne. 34) .and. (fill_numb .ne. 41) .and. \
         (fill_numb .ne. 42) .and. (fill_numb .ne. 43)) then
        ;print("fill_type = " + fill_type)
        ;print("fill_numb = " + fill_numb)
        ;print("area_strs " + n + ": <" + area_strs(n) + ">")
         txres@txFontThicknessF = 0.5 * opt@txFontThicknessF
      end if

      nptns = dimsizes(lon)

      if(any(lon .lt. -180.0)) then
         lon = where(lon .lt. -180.0, -180.0, lon)
      end if
     ;print(" lon = " + lon + ", lat = " + lat)

      txres@txFontColor = font_color(fill_numb)

     ;print(" txres@txFontColor = " + txres@txFontColor)

     ;now fill the polygon
      fill_area(lon, lat, fill_numb, wks, plot, txres, opt)
   end do

   endTime = get_cpu_time()
   print("Time used for areas: " + (endTime - begTime))

   delete([/begTime, endTime, n, info, data_str, latlon_str, lon, lat, \
            nptns/])
end

